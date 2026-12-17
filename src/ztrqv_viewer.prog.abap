*&---------------------------------------------------------------------*
*& Report ZTRQV_VIEWER
*&---------------------------------------------------------------------*
*& Transport request viewer: reads the files of a transport request
*& (data file R*.SID and cofile K*.SID) directly, without import, and
*& shows header data, objects, table contents and sources.
*& The request is only read. Nothing is imported or written to the
*& database, transports are not changed.
*&---------------------------------------------------------------------*
REPORT ztrqv_viewer.

TYPE-POOLS icon.

*----------------------------------------------------------------------*
* Selection screen 1000: input
*----------------------------------------------------------------------*
SELECTION-SCREEN BEGIN OF BLOCK b_src WITH FRAME TITLE TEXT-b01.
PARAMETERS:
  p_req RADIOBUTTON GROUP src DEFAULT 'X' USER-COMMAND src,
  p_srv RADIOBUTTON GROUP src,
  p_fe  RADIOBUTTON GROUP src.
SELECTION-SCREEN END OF BLOCK b_src.

SELECTION-SCREEN BEGIN OF BLOCK b_in WITH FRAME TITLE TEXT-b02.
PARAMETERS:
  p_trkorr TYPE c LENGTH 20 MODIF ID req,
  p_trdir  TYPE c LENGTH 255 LOWER CASE MODIF ID req,
  p_file   TYPE c LENGTH 255 LOWER CASE MODIF ID fil,
  p_lfile  TYPE c LENGTH 60 MODIF ID srv.
SELECTION-SCREEN END OF BLOCK b_in.

SELECTION-SCREEN BEGIN OF BLOCK b_opt WITH FRAME TITLE TEXT-b03.
PARAMETERS:
  p_langu  TYPE sy-langu DEFAULT 'D',
  p_filter TYPE c LENGTH 40 LOWER CASE,
  p_dmode  TYPE c LENGTH 1 DEFAULT 'A'.
SELECTION-SCREEN END OF BLOCK b_opt.

*----------------------------------------------------------------------*
* Selection screen 2000: viewer (controls are docked below)
*----------------------------------------------------------------------*
SELECTION-SCREEN BEGIN OF SCREEN 2000 TITLE TEXT-t20.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(10) TEXT-l01 FOR FIELD p_vflt.
PARAMETERS p_vflt TYPE c LENGTH 40 LOWER CASE.
SELECTION-SCREEN COMMENT 54(9) TEXT-l02 FOR FIELD p_vlang.
PARAMETERS p_vlang TYPE sy-langu.
SELECTION-SCREEN PUSHBUTTON 68(14) bt_appl USER-COMMAND appl.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN PUSHBUTTON 1(28) bt_exps USER-COMMAND exps.
SELECTION-SCREEN PUSHBUTTON 31(28) bt_csv USER-COMMAND csv.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF SCREEN 2000.

*----------------------------------------------------------------------*
* Viewer
*----------------------------------------------------------------------*
CLASS lcl_viewer DEFINITION FINAL.
  PUBLIC SECTION.
    METHODS constructor
      IMPORTING
        !is_request  TYPE zif_trqv_types=>ty_request
        !iv_language TYPE sy-langu
        !iv_filter   TYPE string.
    METHODS show.
    METHODS free.
    METHODS apply
      IMPORTING
        !iv_language TYPE sy-langu
        !iv_filter   TYPE string.
    METHODS export_sources.
    METHODS export_csv.

  PRIVATE SECTION.
    TYPES ty_char255 TYPE c LENGTH 255.
    TYPES ty_source_tab TYPE STANDARD TABLE OF ty_char255 WITH DEFAULT KEY.
    TYPES ty_node_table TYPE STANDARD TABLE OF mtreesnode WITH DEFAULT KEY.

    CONSTANTS:
      BEGIN OF c_kind,
        request TYPE string VALUE 'REQUEST',
        type    TYPE string VALUE 'TYPE',
        object  TYPE string VALUE 'OBJECT',
        source  TYPE string VALUE 'SOURCE',
        section TYPE string VALUE 'SECTION',
        grid    TYPE string VALUE 'GRID',
        folder  TYPE string VALUE 'FOLDER',
      END OF c_kind.

    TYPES:
      BEGIN OF ty_node,
        node_key  TYPE tv_nodekey,
        kind      TYPE string,
        obj_index TYPE i,
        group     TYPE zcl_trqv_describer=>ty_type_group,
        source    TYPE zif_trqv_types=>ty_source,
        section   TYPE zif_trqv_types=>ty_section,
        grid      TYPE zif_trqv_types=>ty_grid,
        obj_name  TYPE string,
      END OF ty_node,
      ty_nodes TYPE HASHED TABLE OF ty_node WITH UNIQUE KEY node_key.

    DATA mo_describer TYPE REF TO zcl_trqv_describer.
    DATA ms_request TYPE zif_trqv_types=>ty_request.
    DATA mv_filter TYPE string.
    DATA mo_dock TYPE REF TO cl_gui_docking_container.
    DATA mo_splitter TYPE REF TO cl_gui_splitter_container.
    DATA mo_left TYPE REF TO cl_gui_container.
    DATA mo_right TYPE REF TO cl_gui_container.
    DATA mo_tree TYPE REF TO cl_gui_simple_tree.
    DATA mt_controls TYPE STANDARD TABLE OF REF TO cl_gui_control WITH DEFAULT KEY.
    DATA mr_grid_data TYPE REF TO data.
    DATA mt_nodes TYPE ty_nodes.
    DATA mt_node_table TYPE ty_node_table.
    DATA mv_counter TYPE i.
    DATA mt_expand TYPE STANDARD TABLE OF tv_nodekey WITH DEFAULT KEY.

    METHODS build_tree.
    METHODS add_node
      IMPORTING
        !iv_parent      TYPE tv_nodekey OPTIONAL
        !iv_text        TYPE string
        !iv_folder      TYPE abap_bool DEFAULT abap_false
        !iv_expanded    TYPE abap_bool DEFAULT abap_false
        !iv_icon        TYPE csequence OPTIONAL
        !is_node        TYPE ty_node OPTIONAL
      RETURNING
        VALUE(rv_key)   TYPE tv_nodekey.
    METHODS add_object_nodes
      IMPORTING
        !iv_parent TYPE tv_nodekey
        !iv_index  TYPE i
        !is_object TYPE zif_trqv_types=>ty_object.
    METHODS on_selection_changed
      FOR EVENT selection_changed OF cl_gui_simple_tree
      IMPORTING
        !node_key.
    METHODS free_controls.
    METHODS display_text
      IMPORTING
        !it_lines TYPE string_table.
    METHODS display_source
      IMPORTING
        !is_source TYPE zif_trqv_types=>ty_source.
    METHODS display_grid
      IMPORTING
        !is_grid TYPE zif_trqv_types=>ty_grid.
ENDCLASS.

DATA go_viewer TYPE REF TO lcl_viewer.

CLASS lcl_viewer IMPLEMENTATION.

  METHOD constructor.
    ms_request = is_request.
    mv_filter = iv_filter.
    CREATE OBJECT mo_describer
      EXPORTING
        is_request  = is_request
        iv_language = iv_language.
  ENDMETHOD.


  METHOD show.
    DATA lt_events TYPE cntl_simple_events.
    DATA ls_event TYPE cntl_simple_event.

    IF mo_dock IS BOUND.
      RETURN.
    ENDIF.

    CREATE OBJECT mo_dock
      EXPORTING
        repid     = sy-repid
        dynnr     = '2000'
        side      = cl_gui_docking_container=>dock_at_bottom
        ratio     = 90
      EXCEPTIONS
        OTHERS    = 1.
    IF sy-subrc <> 0.
      MESSAGE 'Controls cannot be created (SAP GUI for Windows/Java required)'(e01) TYPE 'I' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.

    CREATE OBJECT mo_splitter
      EXPORTING
        parent  = mo_dock
        rows    = 1
        columns = 2.
    mo_splitter->set_column_width( id = 1 width = 35 ).
    mo_left = mo_splitter->get_container( row = 1 column = 1 ).
    mo_right = mo_splitter->get_container( row = 1 column = 2 ).

    CREATE OBJECT mo_tree
      EXPORTING
        parent              = mo_left
        node_selection_mode = cl_gui_simple_tree=>node_sel_mode_single
      EXCEPTIONS
        OTHERS              = 1.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    ls_event-eventid = cl_gui_simple_tree=>eventid_selection_changed.
    ls_event-appl_event = space.
    APPEND ls_event TO lt_events.
    mo_tree->set_registered_events( EXPORTING events = lt_events EXCEPTIONS OTHERS = 1 ).
    SET HANDLER on_selection_changed FOR mo_tree.

    build_tree( ).
    display_text( mo_describer->request_details( ) ).
  ENDMETHOD.


  METHOD apply.
    mo_describer->set_language( iv_language ).
    mv_filter = iv_filter.
    IF mo_tree IS BOUND.
      mo_tree->delete_all_nodes( ).
      build_tree( ).
      display_text( mo_describer->request_details( ) ).
    ENDIF.
  ENDMETHOD.


  METHOD build_tree.
    DATA lt_groups TYPE zcl_trqv_describer=>ty_type_groups.
    DATA ls_group TYPE zcl_trqv_describer=>ty_type_group.
    DATA ls_node TYPE ty_node.
    DATA lv_root TYPE tv_nodekey.
    DATA lv_request TYPE tv_nodekey.
    DATA lv_header TYPE tv_nodekey.
    DATA lv_type TYPE tv_nodekey.
    DATA lv_index TYPE i.
    DATA lv_text TYPE string.
    DATA lt_sections TYPE zif_trqv_types=>ty_sections.
    FIELD-SYMBOLS <ls_object> TYPE zif_trqv_types=>ty_object.
    FIELD-SYMBOLS <ls_section> TYPE zif_trqv_types=>ty_section.

    CLEAR: mt_nodes, mt_node_table, mv_counter, mt_expand.

    ls_node-kind = c_kind-request.
    lv_text = mo_describer->request_description( ).
    IF lv_text IS NOT INITIAL.
      lv_text = |{ ms_request-trkorr } - { lv_text }|.
    ELSE.
      lv_text = ms_request-trkorr.
    ENDIF.
    lv_root = add_node( iv_text = lv_text iv_folder = abap_true iv_expanded = abap_true is_node = ls_node ).

    " request header
    lv_request = add_node( iv_parent = lv_root iv_text = |{ 'Request (header data, documentation, import steps)'(n01) }|
                           iv_folder = abap_true is_node = ls_node ).
    lt_sections = mo_describer->merged_sections( ms_request-header_sections ).
    IF lt_sections IS NOT INITIAL.
      CLEAR ls_node.
      ls_node-kind = c_kind-folder.
      lv_header = add_node( iv_parent = lv_request iv_text = |{ 'Header tables'(n02) } ({ lines( lt_sections ) })|
                            iv_folder = abap_true is_node = ls_node ).
      LOOP AT lt_sections ASSIGNING <ls_section>.
        CLEAR ls_node.
        ls_node-kind = c_kind-section.
        ls_node-section = <ls_section>.
        add_node( iv_parent = lv_header
                  iv_text   = |{ <ls_section>-tabname } ({ <ls_section>-mode }) [{ lines( <ls_section>-rows ) + lines( <ls_section>-patterns ) }]|
                  iv_icon   = icon_list
                  is_node   = ls_node ).
      ENDLOOP.
    ENDIF.

    " object types
    lt_groups = mo_describer->type_groups( mv_filter ).
    LOOP AT lt_groups INTO ls_group.
      CLEAR ls_node.
      ls_node-kind = c_kind-type.
      ls_node-group = ls_group.
      IF ls_group-key = zcl_trqv_describer=>c_corr.
        lv_text = |{ ls_group-text } [CORR, { lines( ls_group-indexes ) }]|.
      ELSE.
        READ TABLE ms_request-objects ASSIGNING <ls_object> INDEX ls_group-indexes[ 1 ].
        lv_text = |{ ls_group-text } [{ <ls_object>-object }, { lines( ls_group-indexes ) }]|.
      ENDIF.
      lv_type = add_node( iv_parent = lv_root iv_text = lv_text iv_folder = abap_true is_node = ls_node ).

      LOOP AT ls_group-indexes INTO lv_index.
        READ TABLE ms_request-objects ASSIGNING <ls_object> INDEX lv_index.
        add_object_nodes( iv_parent = lv_type iv_index = lv_index is_object = <ls_object> ).
      ENDLOOP.
    ENDLOOP.

    mo_tree->add_nodes(
      EXPORTING
        table_structure_name = 'MTREESNODE'
        node_table           = mt_node_table
      EXCEPTIONS
        OTHERS               = 1 ).
    LOOP AT mt_expand INTO lv_root.
      mo_tree->expand_node( EXPORTING node_key = lv_root EXCEPTIONS OTHERS = 1 ).
    ENDLOOP.
  ENDMETHOD.


  METHOD add_object_nodes.
    DATA ls_node TYPE ty_node.
    DATA lv_object TYPE tv_nodekey.
    DATA lv_folder TYPE tv_nodekey.
    DATA lv_text TYPE string.
    DATA lv_description TYPE string.
    DATA lt_sources TYPE zif_trqv_types=>ty_sources.
    DATA lt_methods TYPE zif_trqv_types=>ty_sources.
    DATA lt_functions TYPE zif_trqv_types=>ty_sources.
    DATA lt_includes TYPE zif_trqv_types=>ty_sources.
    DATA lt_sections TYPE zif_trqv_types=>ty_sections.
    DATA ls_grid TYPE zif_trqv_types=>ty_grid.
    FIELD-SYMBOLS <ls_source> TYPE zif_trqv_types=>ty_source.
    FIELD-SYMBOLS <ls_section> TYPE zif_trqv_types=>ty_section.

    lv_description = mo_describer->description( is_object ).
    IF lv_description IS NOT INITIAL.
      lv_text = |{ is_object-obj_name } - { lv_description }|.
    ELSE.
      lv_text = is_object-obj_name.
    ENDIF.
    IF is_object-pgmid = zcl_trqv_describer=>c_corr.
      lv_text = |{ is_object-object } { lv_text }|.
    ENDIF.
    IF mo_describer->is_deletion( is_object ) = abap_true.
      lv_text = |{ lv_text } [{ 'deletion'(n03) }]|.
    ENDIF.

    ls_node-kind = c_kind-object.
    ls_node-obj_index = iv_index.
    lv_object = add_node( iv_parent = iv_parent iv_text = lv_text iv_folder = abap_true is_node = ls_node ).

    " sources
    lt_sources = mo_describer->sources( is_object ).
    LOOP AT lt_sources ASSIGNING <ls_source>.
      CASE <ls_source>-kind.
        WHEN `METHOD`.
          APPEND <ls_source> TO lt_methods.
        WHEN `FUNCTION`.
          APPEND <ls_source> TO lt_functions.
        WHEN `INCLUDE`.
          IF is_object-object = `FUGR` OR lines( lt_sources ) > 1.
            APPEND <ls_source> TO lt_includes.
          ELSE.
            CLEAR ls_node.
            ls_node-kind = c_kind-source.
            ls_node-source = <ls_source>.
            add_node( iv_parent = lv_object iv_text = <ls_source>-name iv_icon = icon_abap is_node = ls_node ).
          ENDIF.
        WHEN OTHERS.
          CLEAR ls_node.
          ls_node-kind = c_kind-source.
          ls_node-source = <ls_source>.
          add_node( iv_parent = lv_object iv_text = <ls_source>-name iv_icon = icon_abap is_node = ls_node ).
      ENDCASE.
    ENDLOOP.

    IF lt_methods IS NOT INITIAL.
      CLEAR ls_node.
      ls_node-kind = c_kind-folder.
      lv_folder = add_node( iv_parent = lv_object iv_text = |{ 'Methods'(n04) } ({ lines( lt_methods ) })|
                            iv_folder = abap_true is_node = ls_node ).
      LOOP AT lt_methods ASSIGNING <ls_source>.
        CLEAR ls_node.
        ls_node-kind = c_kind-source.
        ls_node-source = <ls_source>.
        add_node( iv_parent = lv_folder iv_text = <ls_source>-name iv_icon = icon_abap is_node = ls_node ).
      ENDLOOP.
    ENDIF.
    IF lt_functions IS NOT INITIAL.
      CLEAR ls_node.
      ls_node-kind = c_kind-folder.
      lv_folder = add_node( iv_parent = lv_object iv_text = |{ 'Function modules'(n05) } ({ lines( lt_functions ) })|
                            iv_folder = abap_true is_node = ls_node ).
      LOOP AT lt_functions ASSIGNING <ls_source>.
        CLEAR ls_node.
        ls_node-kind = c_kind-source.
        ls_node-source = <ls_source>.
        add_node( iv_parent = lv_folder iv_text = <ls_source>-name iv_icon = icon_abap is_node = ls_node ).
      ENDLOOP.
    ENDIF.
    IF lt_includes IS NOT INITIAL.
      CLEAR ls_node.
      ls_node-kind = c_kind-folder.
      lv_folder = add_node( iv_parent = lv_object iv_text = |{ 'Includes'(n06) } ({ lines( lt_includes ) })|
                            iv_folder = abap_true is_node = ls_node ).
      LOOP AT lt_includes ASSIGNING <ls_source>.
        CLEAR ls_node.
        ls_node-kind = c_kind-source.
        ls_node-source = <ls_source>.
        add_node( iv_parent = lv_folder iv_text = <ls_source>-name iv_icon = icon_abap is_node = ls_node ).
      ENDLOOP.
    ENDIF.

    " table fields / keys
    IF is_object-object = `TABL`.
      ls_grid = mo_describer->fields_grid( is_object ).
      IF ls_grid-rows IS NOT INITIAL.
        CLEAR ls_node.
        ls_node-kind = c_kind-grid.
        ls_node-grid = ls_grid.
        add_node( iv_parent = lv_object iv_text = |{ 'Fields'(n07) } ({ lines( ls_grid-rows ) })| iv_icon = icon_list is_node = ls_node ).
      ENDIF.
    ENDIF.
    IF is_object-object = `TABU` OR is_object-object = `TDAT` OR is_object-object = `VDAT` OR is_object-object = `CDAT`.
      ls_grid = mo_describer->keys_grid( is_object ).
      IF ls_grid-rows IS NOT INITIAL.
        CLEAR ls_node.
        ls_node-kind = c_kind-grid.
        ls_node-grid = ls_grid.
        add_node( iv_parent = lv_object iv_text = |{ 'Keys'(n08) } ({ lines( ls_grid-rows ) })| iv_icon = icon_list is_node = ls_node ).
      ENDIF.
    ENDIF.

    " all table sections
    lt_sections = mo_describer->merged_sections( is_object-sections ).
    IF lt_sections IS NOT INITIAL.
      CLEAR ls_node.
      ls_node-kind = c_kind-folder.
      lv_folder = add_node( iv_parent = lv_object iv_text = |{ 'Tables'(n09) } ({ lines( lt_sections ) })|
                            iv_folder = abap_true is_node = ls_node ).
      LOOP AT lt_sections ASSIGNING <ls_section>.
        CLEAR ls_node.
        ls_node-kind = c_kind-section.
        ls_node-section = <ls_section>.
        ls_node-obj_name = is_object-obj_name.
        add_node( iv_parent = lv_folder
                  iv_text   = |{ <ls_section>-tabname } ({ <ls_section>-mode }) [{ lines( <ls_section>-rows ) + lines( <ls_section>-patterns ) }]|
                  iv_icon   = icon_list
                  is_node   = ls_node ).
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD add_node.
    DATA ls_tree_node TYPE mtreesnode.
    DATA ls_node TYPE ty_node.

    mv_counter = mv_counter + 1.
    rv_key = |N{ mv_counter WIDTH = 9 ALIGN = RIGHT PAD = '0' }|.

    ls_tree_node-node_key = rv_key.
    IF iv_parent IS NOT INITIAL.
      ls_tree_node-relatkey = iv_parent.
      ls_tree_node-relatship = cl_gui_simple_tree=>relat_last_child.
    ENDIF.
    ls_tree_node-isfolder = iv_folder.
    ls_tree_node-expander = iv_folder.
    IF iv_icon IS NOT INITIAL.
      ls_tree_node-n_image = iv_icon.
      ls_tree_node-exp_image = iv_icon.
    ENDIF.
    ls_tree_node-text = iv_text.
    APPEND ls_tree_node TO mt_node_table.

    ls_node = is_node.
    ls_node-node_key = rv_key.
    INSERT ls_node INTO TABLE mt_nodes.
    IF iv_expanded = abap_true.
      APPEND rv_key TO mt_expand.
    ENDIF.
  ENDMETHOD.


  METHOD on_selection_changed.
    DATA ls_node TYPE ty_node.
    DATA ls_object TYPE zif_trqv_types=>ty_object.

    READ TABLE mt_nodes INTO ls_node WITH TABLE KEY node_key = node_key.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    CASE ls_node-kind.
      WHEN c_kind-request.
        display_text( mo_describer->request_details( ) ).
      WHEN c_kind-type.
        display_grid( mo_describer->type_grid( ls_node-group ) ).
      WHEN c_kind-object.
        READ TABLE ms_request-objects INTO ls_object INDEX ls_node-obj_index.
        IF sy-subrc = 0.
          display_text( mo_describer->object_details( ls_object ) ).
        ENDIF.
      WHEN c_kind-source.
        display_source( ls_node-source ).
      WHEN c_kind-section.
        display_grid( mo_describer->section_grid( is_section = ls_node-section iv_obj_name = ls_node-obj_name ) ).
      WHEN c_kind-grid.
        display_grid( ls_node-grid ).
    ENDCASE.
  ENDMETHOD.


  METHOD free_controls.
    DATA lo_control TYPE REF TO cl_gui_control.

    LOOP AT mt_controls INTO lo_control.
      lo_control->free( EXCEPTIONS OTHERS = 1 ).
    ENDLOOP.
    CLEAR: mt_controls, mr_grid_data.
  ENDMETHOD.


  METHOD display_text.
    DATA lo_text TYPE REF TO cl_gui_textedit.
    DATA lv_text TYPE string.

    IF mo_right IS NOT BOUND.
      RETURN.
    ENDIF.
    free_controls( ).
    CREATE OBJECT lo_text
      EXPORTING
        parent        = mo_right
        wordwrap_mode = cl_gui_textedit=>wordwrap_off
      EXCEPTIONS
        OTHERS        = 1.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    APPEND lo_text TO mt_controls.
    lo_text->set_toolbar_mode( 0 ).
    lo_text->set_statusbar_mode( 0 ).
    lo_text->set_font_fixed( 1 ).
    CONCATENATE LINES OF it_lines INTO lv_text SEPARATED BY cl_abap_char_utilities=>cr_lf.
    lo_text->set_textstream( lv_text ).
    lo_text->set_readonly_mode( 1 ).
  ENDMETHOD.


  METHOD display_source.
    DATA lo_editor TYPE REF TO cl_gui_abapedit.
    DATA lt_source TYPE ty_source_tab.
    DATA lv_line TYPE string.

    IF mo_right IS NOT BOUND.
      RETURN.
    ENDIF.
    free_controls( ).
    LOOP AT is_source-lines INTO lv_line.
      APPEND lv_line TO lt_source.
    ENDLOOP.
    CREATE OBJECT lo_editor
      EXPORTING
        parent = mo_right
      EXCEPTIONS
        OTHERS = 1.
    IF sy-subrc <> 0.
      display_text( is_source-lines ).
      RETURN.
    ENDIF.
    APPEND lo_editor TO mt_controls.
    lo_editor->set_text( EXPORTING table = lt_source EXCEPTIONS OTHERS = 1 ).
    lo_editor->set_readonly_mode( 1 ).
    lo_editor->set_toolbar_mode( 0 ).
  ENDMETHOD.


  METHOD display_grid.
    DATA lo_split TYPE REF TO cl_gui_splitter_container.
    DATA lo_top TYPE REF TO cl_gui_container.
    DATA lo_bottom TYPE REF TO cl_gui_container.
    DATA lo_text TYPE REF TO cl_gui_textedit.
    DATA lo_grid TYPE REF TO cl_gui_alv_grid.
    DATA lt_components TYPE cl_abap_structdescr=>component_table.
    DATA ls_component LIKE LINE OF lt_components.
    DATA lo_struct TYPE REF TO cl_abap_structdescr.
    DATA lo_table TYPE REF TO cl_abap_tabledescr.
    DATA lt_fcat TYPE lvc_t_fcat.
    DATA ls_fcat TYPE lvc_s_fcat.
    DATA ls_layout TYPE lvc_s_layo.
    DATA lt_columns TYPE string_table.
    DATA lt_rows LIKE is_grid-rows.
    DATA lt_cells TYPE string_table.
    DATA lv_value TYPE string.
    DATA lv_col TYPE i.
    DATA lv_text TYPE string.
    DATA lt_widths TYPE STANDARD TABLE OF i WITH DEFAULT KEY.
    FIELD-SYMBOLS <lt_table> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <ls_line> TYPE any.
    FIELD-SYMBOLS <lv_cell> TYPE any.
    FIELD-SYMBOLS <lt_cells> TYPE string_table.
    FIELD-SYMBOLS <ls_common> TYPE zif_trqv_types=>ty_value.
    FIELD-SYMBOLS <lv_width> TYPE i.

    IF mo_right IS NOT BOUND.
      RETURN.
    ENDIF.
    free_controls( ).

    " one row: field / value list
    IF is_grid-single = abap_true.
      lt_columns = VALUE #( ( `FIELD` ) ( `VALUE` ) ).
      READ TABLE is_grid-rows ASSIGNING <lt_cells> INDEX 1.
      LOOP AT is_grid-columns INTO lv_value.
        lv_col = sy-tabix.
        CLEAR: lt_cells, lv_text.
        APPEND lv_value TO lt_cells.
        READ TABLE <lt_cells> INTO lv_text INDEX lv_col.
        APPEND lv_text TO lt_cells.
        APPEND lt_cells TO lt_rows.
      ENDLOOP.
    ELSE.
      lt_columns = is_grid-columns.
      lt_rows = is_grid-rows.
    ENDIF.

    CREATE OBJECT lo_split
      EXPORTING
        parent  = mo_right
        rows    = 2
        columns = 1.
    APPEND lo_split TO mt_controls.
    lo_split->set_row_height( id = 1 height = 15 ).
    lo_top = lo_split->get_container( row = 1 column = 1 ).
    lo_bottom = lo_split->get_container( row = 2 column = 1 ).

    " title and values equal in all rows
    lv_text = is_grid-title.
    IF is_grid-common IS NOT INITIAL.
      lv_text = |{ lv_text }{ cl_abap_char_utilities=>cr_lf }{ 'Equal in all rows:'(g01) }|.
      LOOP AT is_grid-common ASSIGNING <ls_common>.
        lv_text = |{ lv_text }{ cl_abap_char_utilities=>cr_lf }  { <ls_common>-name } = { <ls_common>-value }|.
      ENDLOOP.
    ENDIF.
    CREATE OBJECT lo_text
      EXPORTING
        parent        = lo_top
        wordwrap_mode = cl_gui_textedit=>wordwrap_off
      EXCEPTIONS
        OTHERS        = 1.
    IF sy-subrc = 0.
      lo_text->set_toolbar_mode( 0 ).
      lo_text->set_statusbar_mode( 0 ).
      lo_text->set_textstream( lv_text ).
      lo_text->set_readonly_mode( 1 ).
    ENDIF.

    IF lt_columns IS INITIAL.
      RETURN.
    ENDIF.

    " dynamic table with columns C001, C002, ...
    LOOP AT lt_columns INTO lv_value.
      APPEND strlen( lv_value ) TO lt_widths.
    ENDLOOP.
    LOOP AT lt_rows ASSIGNING <lt_cells>.
      LOOP AT <lt_cells> INTO lv_value.
        READ TABLE lt_widths ASSIGNING <lv_width> INDEX sy-tabix.
        IF sy-subrc = 0 AND strlen( lv_value ) > <lv_width>.
          <lv_width> = strlen( lv_value ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    LOOP AT lt_columns INTO lv_value.
      lv_col = sy-tabix.
      CLEAR ls_component.
      ls_component-name = |C{ lv_col WIDTH = 3 ALIGN = RIGHT PAD = '0' }|.
      ls_component-type = cl_abap_elemdescr=>get_c( zcl_trqv_describer=>c_max_cell + 20 ).
      APPEND ls_component TO lt_components.

      CLEAR ls_fcat.
      ls_fcat-fieldname = ls_component-name.
      ls_fcat-coltext = lv_value.
      ls_fcat-scrtext_l = lv_value.
      ls_fcat-scrtext_m = lv_value.
      ls_fcat-scrtext_s = lv_value.
      ls_fcat-tooltip = lv_value.
      ls_fcat-inttype = 'C'.
      ls_fcat-datatype = 'CHAR'.
      ls_fcat-intlen = zcl_trqv_describer=>c_max_cell + 20.
      ls_fcat-outputlen = lt_widths[ lv_col ] + 1.
      ls_fcat-lowercase = abap_true.
      APPEND ls_fcat TO lt_fcat.
    ENDLOOP.

    lo_struct = cl_abap_structdescr=>create( lt_components ).
    lo_table = cl_abap_tabledescr=>create( lo_struct ).
    CREATE DATA mr_grid_data TYPE HANDLE lo_table.
    ASSIGN mr_grid_data->* TO <lt_table>.

    LOOP AT lt_rows ASSIGNING <lt_cells>.
      APPEND INITIAL LINE TO <lt_table> ASSIGNING <ls_line>.
      LOOP AT <lt_cells> INTO lv_value.
        ASSIGN COMPONENT sy-tabix OF STRUCTURE <ls_line> TO <lv_cell>.
        IF sy-subrc = 0.
          <lv_cell> = lv_value.
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    CREATE OBJECT lo_grid
      EXPORTING
        i_parent = lo_bottom
      EXCEPTIONS
        OTHERS   = 1.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    APPEND lo_grid TO mt_controls.
    ls_layout-zebra = abap_true.
    ls_layout-sel_mode = 'A'.
    ls_layout-no_rowmark = abap_true.
    lo_grid->set_table_for_first_display(
      EXPORTING
        is_layout       = ls_layout
      CHANGING
        it_outtab       = <lt_table>
        it_fieldcatalog = lt_fcat
      EXCEPTIONS
        OTHERS          = 1 ).
  ENDMETHOD.


  METHOD export_sources.
    DATA lo_exporter TYPE REF TO zcl_trqv_exporter.
    DATA lt_files TYPE zcl_trqv_exporter=>ty_files.
    DATA lv_directory TYPE string.
    DATA lv_count TYPE i.
    DATA lx_error TYPE REF TO zcx_trqv_error.

    CREATE OBJECT lo_exporter EXPORTING io_describer = mo_describer.
    lt_files = lo_exporter->source_files( ).
    IF lt_files IS INITIAL.
      MESSAGE 'The request contains no sources'(m01) TYPE 'S'.
      RETURN.
    ENDIF.

    cl_gui_frontend_services=>directory_browse(
      EXPORTING
        window_title    = |{ 'Target directory for the sources'(m02) }|
      CHANGING
        selected_folder = lv_directory
      EXCEPTIONS
        OTHERS          = 1 ).
    IF sy-subrc <> 0 OR lv_directory IS INITIAL.
      RETURN.
    ENDIF.

    TRY.
        lv_count = lo_exporter->download( iv_directory = lv_directory it_files = lt_files ).
        MESSAGE |{ lv_count } { 'files written to'(m03) } { lv_directory }| TYPE 'S'.
      CATCH zcx_trqv_error INTO lx_error.
        MESSAGE lx_error->get_text( ) TYPE 'S' DISPLAY LIKE 'E'.
    ENDTRY.
  ENDMETHOD.


  METHOD export_csv.
    DATA lo_exporter TYPE REF TO zcl_trqv_exporter.
    DATA lt_lines TYPE string_table.
    DATA lv_filename TYPE string.
    DATA lv_path TYPE string.
    DATA lv_fullpath TYPE string.
    DATA lv_action TYPE i.

    CREATE OBJECT lo_exporter EXPORTING io_describer = mo_describer.
    lt_lines = lo_exporter->object_list_csv( ).

    cl_gui_frontend_services=>file_save_dialog(
      EXPORTING
        default_extension = 'csv'
        default_file_name = |{ ms_request-trkorr }_objects.csv|
      CHANGING
        filename          = lv_filename
        path              = lv_path
        fullpath          = lv_fullpath
        user_action       = lv_action
      EXCEPTIONS
        OTHERS            = 1 ).
    IF sy-subrc <> 0 OR lv_action <> cl_gui_frontend_services=>action_ok.
      RETURN.
    ENDIF.

    cl_gui_frontend_services=>gui_download(
      EXPORTING
        filename = lv_fullpath
        filetype = 'ASC'
        codepage = '4110'
      CHANGING
        data_tab = lt_lines
      EXCEPTIONS
        OTHERS   = 1 ).
    IF sy-subrc = 0.
      MESSAGE |{ 'Object list written to'(m04) } { lv_fullpath }| TYPE 'S'.
    ELSE.
      MESSAGE 'Object list could not be written'(m05) TYPE 'S' DISPLAY LIKE 'E'.
    ENDIF.
  ENDMETHOD.


  METHOD free.
    free_controls( ).
    IF mo_tree IS BOUND.
      mo_tree->free( EXCEPTIONS OTHERS = 1 ).
    ENDIF.
    IF mo_splitter IS BOUND.
      mo_splitter->free( EXCEPTIONS OTHERS = 1 ).
    ENDIF.
    IF mo_dock IS BOUND.
      mo_dock->free( EXCEPTIONS OTHERS = 1 ).
    ENDIF.
    CLEAR: mo_tree, mo_splitter, mo_dock, mo_left, mo_right.
  ENDMETHOD.
ENDCLASS.

*----------------------------------------------------------------------*
* Load the request
*----------------------------------------------------------------------*
FORM load_request
  CHANGING
    cs_request TYPE zif_trqv_types=>ty_request
  RAISING
    zcx_trqv_error.

  DATA lo_source TYPE REF TO zcl_trqv_file_source.
  DATA ls_pair TYPE zcl_trqv_file_source=>ty_pair.
  DATA lv_location TYPE c LENGTH 1.
  DATA lv_data TYPE xstring.
  DATA lv_cofile TYPE xstring.
  DATA lv_trkorr TYPE string.

  IF p_fe = abap_true.
    lv_location = zcl_trqv_file_source=>c_location-frontend.
  ELSE.
    lv_location = zcl_trqv_file_source=>c_location-server.
  ENDIF.
  CREATE OBJECT lo_source
    EXPORTING
      iv_location     = lv_location
      iv_logical_file = condense( p_lfile ).

  IF p_req = abap_true.
    ls_pair = lo_source->pair_for_request( iv_trkorr = condense( p_trkorr ) iv_trans_dir = condense( p_trdir ) ).
  ELSE.
    ls_pair = lo_source->resolve_pair( condense( p_file ) ).
  ENDIF.

  lv_data = lo_source->read( ls_pair-data_file ).
  cs_request = zcl_trqv_parser=>parse_file( iv_data = lv_data iv_mode = p_dmode ).
  cs_request-data_file = ls_pair-data_file.
  IF cs_request-trkorr IS INITIAL.
    lv_trkorr = ls_pair-trkorr.
    cs_request-trkorr = lv_trkorr.
  ENDIF.

  " cofile is optional
  IF ls_pair-cofile_file IS NOT INITIAL.
    TRY.
        lv_cofile = lo_source->read( ls_pair-cofile_file ).
        cs_request-cofile = zcl_trqv_cofile=>parse( lv_cofile ).
        cs_request-cofile_file = ls_pair-cofile_file.
      CATCH zcx_trqv_error ##NO_HANDLER.
        " shown as "no cofile found"
    ENDTRY.
  ENDIF.
ENDFORM.

*----------------------------------------------------------------------*
* Events
*----------------------------------------------------------------------*
INITIALIZATION.
  p_trdir = zcl_trqv_file_source=>default_trans_dir( ).
  bt_appl = 'Apply'(b10).
  bt_exps = 'Export sources (abapGit)'(b11).
  bt_csv = 'Export object list (CSV)'(b12).

AT SELECTION-SCREEN OUTPUT.
  DATA lt_exclude TYPE STANDARD TABLE OF sy-ucomm WITH DEFAULT KEY.

  CASE sy-dynnr.
    WHEN '1000'.
      LOOP AT SCREEN.
        IF screen-group1 = 'REQ' AND p_req = abap_false.
          screen-input = 0.
        ENDIF.
        IF screen-group1 = 'FIL' AND p_req = abap_true.
          screen-input = 0.
        ENDIF.
        IF screen-group1 = 'SRV' AND p_fe = abap_true.
          screen-input = 0.
        ENDIF.
        MODIFY SCREEN.
      ENDLOOP.
    WHEN '2000'.
      " no "Execute" on the viewer screen
      APPEND 'ONLI' TO lt_exclude.
      APPEND 'PRIN' TO lt_exclude.
      APPEND 'SJOB' TO lt_exclude.
      CALL FUNCTION 'RS_SET_SELSCREEN_STATUS'
        EXPORTING
          p_status  = sy-pfkey
        TABLES
          p_exclude = lt_exclude.
      IF go_viewer IS BOUND.
        go_viewer->show( ).
      ENDIF.
  ENDCASE.

AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_file.
  DATA lt_files TYPE filetable.
  DATA lv_rc TYPE i.
  DATA lv_action TYPE i.
  DATA lv_server_path TYPE c LENGTH 255.
  DATA lt_dynp TYPE STANDARD TABLE OF dynpread WITH DEFAULT KEY.
  DATA ls_dynp TYPE dynpread.

  " current radio button values
  ls_dynp-fieldname = 'P_FE'.
  APPEND ls_dynp TO lt_dynp.
  CALL FUNCTION 'DYNP_VALUES_READ'
    EXPORTING
      dyname     = sy-repid
      dynumb     = sy-dynnr
    TABLES
      dynpfields = lt_dynp
    EXCEPTIONS
      OTHERS     = 1.
  IF sy-subrc = 0.
    READ TABLE lt_dynp INTO ls_dynp INDEX 1.
    p_fe = ls_dynp-fieldvalue.
  ENDIF.

  IF p_fe = abap_true.
    cl_gui_frontend_services=>file_open_dialog(
      EXPORTING
        window_title = |{ 'Transport file (data file R* or cofile K*)'(f01) }|
      CHANGING
        file_table   = lt_files
        rc           = lv_rc
        user_action  = lv_action
      EXCEPTIONS
        OTHERS       = 1 ).
    IF sy-subrc = 0 AND lv_action = cl_gui_frontend_services=>action_ok AND lt_files IS NOT INITIAL.
      p_file = lt_files[ 1 ]-filename.
    ENDIF.
  ELSE.
    lv_server_path = |{ condense( p_trdir ) }/data/|.
    TRY.
        CALL FUNCTION 'F4_DXFILENAME_TOPRECURSION'
          EXPORTING
            i_location_flag = 'A'
            i_server        = '?'
            i_path          = lv_server_path
            filemask        = '*'
            fileoperation   = 'R'
          IMPORTING
            o_path          = lv_server_path
          EXCEPTIONS
            OTHERS          = 1.
        IF sy-subrc = 0 AND lv_server_path IS NOT INITIAL.
          p_file = lv_server_path.
        ENDIF.
      CATCH cx_sy_dyn_call_error.
        MESSAGE 'No server file F4 available; please enter the path'(f02) TYPE 'S'.
    ENDTRY.
  ENDIF.

AT SELECTION-SCREEN.
  CASE sy-dynnr.
    WHEN '1000'.
      IF sy-ucomm = 'ONLI'.
        IF p_req = abap_true AND p_trkorr IS INITIAL.
          MESSAGE 'Please enter a request number'(v01) TYPE 'E'.
        ELSEIF p_req = abap_false AND p_file IS INITIAL.
          MESSAGE 'Please enter a file name'(v02) TYPE 'E'.
        ENDIF.
        IF p_dmode NA 'AGO'.
          MESSAGE 'Decompression: A = automatic, G = CL_ABAP_GZIP only, O = own inflate only'(v03) TYPE 'E'.
        ENDIF.
      ENDIF.
    WHEN '2000'.
      IF go_viewer IS BOUND.
        CASE sy-ucomm.
          WHEN 'APPL'.
            go_viewer->apply( iv_language = p_vlang iv_filter = condense( p_vflt ) ).
          WHEN 'EXPS'.
            go_viewer->export_sources( ).
          WHEN 'CSV'.
            go_viewer->export_csv( ).
        ENDCASE.
      ENDIF.
  ENDCASE.

START-OF-SELECTION.
  DATA gs_request TYPE zif_trqv_types=>ty_request.
  DATA gx_error TYPE REF TO zcx_trqv_error.

  TRY.
      PERFORM load_request CHANGING gs_request.
    CATCH zcx_trqv_error INTO gx_error.
      MESSAGE gx_error->get_text( ) TYPE 'I' DISPLAY LIKE 'E'.
      RETURN.
  ENDTRY.

  CREATE OBJECT go_viewer
    EXPORTING
      is_request  = gs_request
      iv_language = p_langu
      iv_filter   = condense( p_filter ).
  p_vflt = p_filter.
  p_vlang = p_langu.

  CALL SELECTION-SCREEN 2000.

  go_viewer->free( ).
  FREE go_viewer.

CLASS ltcl_describer DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CLASS-DATA gs_request TYPE zif_trqv_types=>ty_request.
    DATA mo_cut TYPE REF TO zcl_trqv_describer.

    CLASS-METHODS class_setup RAISING zcx_trqv_error.
    METHODS setup.

    METHODS description_language FOR TESTING.
    METHODS description_fallback_english FOR TESTING.
    METHODS format_values FOR TESTING.
    METHODS class_full_source FOR TESTING.
    METHODS class_methods_and_locals FOR TESTING.
    METHODS section_grid_sorted FOR TESTING.
    METHODS grid_common_and_empty FOR TESTING.
    METHODS grid_single_row FOR TESTING.
    METHODS grid_drop_object_name FOR TESTING.
    METHODS type_groups_corr_last FOR TESTING.
    METHODS filter FOR TESTING.
    METHODS request_details FOR TESTING.
    METHODS merged_sections FOR TESTING.
    METHODS trdir_header FOR TESTING.
    METHODS abapgit_names FOR TESTING.
ENDCLASS.


CLASS ltcl_describer IMPLEMENTATION.

  METHOD class_setup.
    gs_request = zcl_trqv_parser=>parse_file(
      iv_data = zcl_trqv_test_data=>get( `FILE` )
      iv_mode = zcl_trqv_lzh_decompressor=>c_mode-own_only ).
  ENDMETHOD.

  METHOD setup.
    CREATE OBJECT mo_cut
      EXPORTING
        is_request  = gs_request
        iv_language     = 'D'
        iv_system_texts = abap_false.
  ENDMETHOD.

  METHOD description_language.
    cl_abap_unit_assert=>assert_equals( act = mo_cut->description( gs_request-objects[ 1 ] ) exp = `Demo Klasse` ).
    mo_cut->set_language( 'E' ).
    cl_abap_unit_assert=>assert_equals( act = mo_cut->description( gs_request-objects[ 1 ] ) exp = `Demo class` ).
  ENDMETHOD.

  METHOD description_fallback_english.
    mo_cut->set_language( 'F' ).
    cl_abap_unit_assert=>assert_equals( act = mo_cut->description( gs_request-objects[ 1 ] ) exp = `Demo class` ).
    " no text table
    cl_abap_unit_assert=>assert_initial( mo_cut->description( gs_request-objects[ 2 ] ) ).
  ENDMETHOD.

  METHOD format_values.
    cl_abap_unit_assert=>assert_equals(
      act = mo_cut->format_value( iv_tabname = `E070` iv_field = `TRSTATUS` iv_value = `R` )
      exp = `R (released)` ).
    cl_abap_unit_assert=>assert_equals(
      act = mo_cut->format_value( iv_tabname = `SEOCLASSDF` iv_field = `CATEGORY` iv_value = `00` )
      exp = `00 (general)` ).
    " type N: leading zeros removed, zero stays 0
    cl_abap_unit_assert=>assert_equals(
      act = mo_cut->format_value( iv_tabname = `E071` iv_field = `AS4POS` iv_value = `000012` )
      exp = `12` ).
    cl_abap_unit_assert=>assert_equals(
      act = mo_cut->format_value( iv_tabname = `E071` iv_field = `AS4POS` iv_value = `000000` )
      exp = `0` ).
    " type D only zeros: initial
    cl_abap_unit_assert=>assert_initial(
      mo_cut->format_value( iv_tabname = `E070` iv_field = `AS4DATE` iv_value = `00000000` ) ).
    " cut to 60 characters
    cl_abap_unit_assert=>assert_equals(
      act = strlen( mo_cut->format_value( iv_tabname = `X` iv_field = `Y` iv_value = repeat( val = `a` occ = 80 ) ) )
      exp = 60 ).
  ENDMETHOD.

  METHOD class_full_source.
    DATA lt_sources TYPE zif_trqv_types=>ty_sources.
    DATA ls_source TYPE zif_trqv_types=>ty_source.
    DATA lt_expected TYPE string_table.

    lt_sources = mo_cut->sources( gs_request-objects[ 1 ] ).
    READ TABLE lt_sources INTO ls_source WITH KEY kind = `FULL`.
    cl_abap_unit_assert=>assert_subrc( ).
    lt_expected = VALUE #(
      ( `CLASS zcl_demo DEFINITION PUBLIC.` )
      ( `  PUBLIC SECTION.` )
      ( `    METHODS run.` )
      ( `` )
      ( `  PROTECTED SECTION.` )
      ( `` )
      ( `  PRIVATE SECTION.` )
      ( `ENDCLASS.` )
      ( `` )
      ( `` )
      ( `CLASS zcl_demo IMPLEMENTATION.` )
      ( `` )
      ( `  METHOD run.` )
      ( `  ENDMETHOD.` )
      ( `ENDCLASS.` ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_source-lines exp = lt_expected ).
    cl_abap_unit_assert=>assert_equals( act = ls_source-filename exp = `zcl_demo.clas.abap` ).
  ENDMETHOD.

  METHOD class_methods_and_locals.
    DATA lt_sources TYPE zif_trqv_types=>ty_sources.
    DATA ls_source TYPE zif_trqv_types=>ty_source.

    lt_sources = mo_cut->sources( gs_request-objects[ 1 ] ).
    READ TABLE lt_sources INTO ls_source WITH KEY kind = `METHOD`.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( act = ls_source-name exp = `RUN` ).
    " CCIMP only with generated comment: not shown; CP not shown
    READ TABLE lt_sources WITH KEY kind = `LOCAL_IMP` TRANSPORTING NO FIELDS.
    cl_abap_unit_assert=>assert_subrc( exp = 4 ).
    READ TABLE lt_sources WITH KEY kind = `INCLUDE` TRANSPORTING NO FIELDS.
    cl_abap_unit_assert=>assert_subrc( exp = 4 ).
    READ TABLE lt_sources WITH KEY kind = `DEFINITION` TRANSPORTING NO FIELDS.
    cl_abap_unit_assert=>assert_subrc( ).
  ENDMETHOD.

  METHOD section_grid_sorted.
    DATA ls_section TYPE zif_trqv_types=>ty_section.
    DATA ls_grid TYPE zif_trqv_types=>ty_grid.

    LOOP AT gs_request-objects[ 1 ]-sections INTO ls_section WHERE tabname = `ZTEST` AND mode = `REPC`.
      EXIT.
    ENDLOOP.
    ls_grid = mo_cut->section_grid( is_section = ls_section iv_obj_name = `ZCL_DEMO` ).
    " sorted by POSITION: A (1) before B (2)
    cl_abap_unit_assert=>assert_equals( act = ls_grid-rows[ 1 ][ 1 ] exp = `A` ).
    cl_abap_unit_assert=>assert_equals( act = ls_grid-columns[ 1 ] exp = `NAME` ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_grid-rows ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = ls_grid-single exp = abap_false ).
  ENDMETHOD.

  METHOD grid_common_and_empty.
    DATA ls_section TYPE zif_trqv_types=>ty_section.
    DATA ls_grid TYPE zif_trqv_types=>ty_grid.

    ls_section-tabname = `E071`.
    ls_section-mode = `REP`.
    ls_section-rows = VALUE #(
      ( values = VALUE #( ( name = `TRKORR` value = `TSTK900001` ) ( name = `AS4POS` value = `000001` )
                          ( name = `PGMID` value = `R3TR` ) ( name = `OBJECT` value = `CLAS` )
                          ( name = `OBJ_NAME` value = `ZCL_A` ) ( name = `OBJFUNC` value = `` ) ) )
      ( values = VALUE #( ( name = `TRKORR` value = `TSTK900001` ) ( name = `AS4POS` value = `000002` )
                          ( name = `PGMID` value = `R3TR` ) ( name = `OBJECT` value = `CLAS` )
                          ( name = `OBJ_NAME` value = `ZCL_B` ) ( name = `OBJFUNC` value = `` ) ) ) ).
    ls_grid = mo_cut->section_grid( ls_section ).
    " OBJFUNC empty in all rows: dropped; TRKORR, PGMID, OBJECT equal: common
    cl_abap_unit_assert=>assert_equals( act = ls_grid-columns exp = VALUE string_table( ( `AS4POS` ) ( `OBJ_NAME` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_grid-common ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = ls_grid-common[ 1 ]-name exp = `TRKORR` ).
    cl_abap_unit_assert=>assert_equals( act = ls_grid-rows[ 2 ][ 1 ] exp = `2` ).
  ENDMETHOD.

  METHOD grid_single_row.
    DATA ls_section TYPE zif_trqv_types=>ty_section.
    DATA ls_grid TYPE zif_trqv_types=>ty_grid.
    DATA lt_lines TYPE string_table.

    READ TABLE gs_request-header_sections INTO ls_section WITH KEY tabname = `E070`.
    ls_grid = mo_cut->section_grid( ls_section ).
    cl_abap_unit_assert=>assert_equals( act = ls_grid-single exp = abap_true ).
    lt_lines = mo_cut->grid_to_text( ls_grid ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_lines ) exp = lines( ls_grid-columns ) ).
  ENDMETHOD.

  METHOD grid_drop_object_name.
    DATA ls_section TYPE zif_trqv_types=>ty_section.
    DATA ls_grid TYPE zif_trqv_types=>ty_grid.

    LOOP AT gs_request-objects[ 1 ]-sections INTO ls_section WHERE tabname = `SEOCLASSTX`.
      EXIT.
    ENDLOOP.
    ls_grid = mo_cut->section_grid( is_section = ls_section iv_obj_name = `ZCL_DEMO` ).
    READ TABLE ls_grid-columns WITH KEY table_line = `CLSNAME` TRANSPORTING NO FIELDS.
    cl_abap_unit_assert=>assert_subrc( exp = 4 ).
    READ TABLE ls_grid-common WITH KEY name = `CLSNAME` TRANSPORTING NO FIELDS.
    cl_abap_unit_assert=>assert_subrc( exp = 4 ).
  ENDMETHOD.

  METHOD type_groups_corr_last.
    DATA lt_groups TYPE zcl_trqv_describer=>ty_type_groups.

    lt_groups = mo_cut->type_groups( ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_groups ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = lt_groups[ 3 ]-key exp = zcl_trqv_describer=>c_corr ).
    cl_abap_unit_assert=>assert_equals( act = lt_groups[ 3 ]-text exp = `Transport management` ).
  ENDMETHOD.

  METHOD filter.
    cl_abap_unit_assert=>assert_true( mo_cut->matches_filter( is_object = gs_request-objects[ 1 ] iv_filter = `zcl_d?mo` ) ).
    cl_abap_unit_assert=>assert_true( mo_cut->matches_filter( is_object = gs_request-objects[ 1 ] iv_filter = `*klasse*` ) ).
    cl_abap_unit_assert=>assert_true( mo_cut->matches_filter( is_object = gs_request-objects[ 1 ] iv_filter = `demo` ) ).
    cl_abap_unit_assert=>assert_false( mo_cut->matches_filter( is_object = gs_request-objects[ 1 ] iv_filter = `zcl_x*` ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo_cut->type_groups( `ZTEST` ) ) exp = 1 ).
  ENDMETHOD.

  METHOD request_details.
    DATA lt_lines TYPE string_table.
    DATA lv_text TYPE string.

    lt_lines = mo_cut->request_details( ).
    CONCATENATE LINES OF lt_lines INTO lv_text SEPARATED BY cl_abap_char_utilities=>newline.
    cl_abap_unit_assert=>assert_char_cp( act = lv_text exp = `*Testauftrag*` ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_text exp = `*R (released)*` ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_text exp = `*Source System = TST*` ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_text exp = `*no cofile found*` ).
    cl_abap_unit_assert=>assert_equals( act = mo_cut->request_description( ) exp = `Testauftrag` ).
  ENDMETHOD.

  METHOD merged_sections.
    DATA lt_sections TYPE zif_trqv_types=>ty_sections.

    lt_sections = mo_cut->merged_sections( gs_request-objects[ 1 ]-sections ).
    " SEOCLASSTX, ZTEST REPC, ZTEST DELL (has key pattern); ABAPREADREPOS excluded
    cl_abap_unit_assert=>assert_equals( act = lines( lt_sections ) exp = 3 ).
    lt_sections = mo_cut->merged_sections( it_sections = gs_request-objects[ 1 ]-sections iv_with_sources = abap_true ).
    " all ABAPREADREPOS sections of mode REP merged into one
    cl_abap_unit_assert=>assert_equals( act = lines( lt_sections ) exp = 4 ).
  ENDMETHOD.

  METHOD trdir_header.
    DATA lt_values TYPE zif_trqv_types=>ty_values.

    lt_values = mo_cut->trdir_attributes( `K DEV` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_parser=>get_value( it_values = lt_values iv_name = `SUBC` ) exp = `K` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_parser=>get_value( it_values = lt_values iv_name = `UNAM` ) exp = `DEV` ).
    cl_abap_unit_assert=>assert_equals(
      act = mo_cut->format_value( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `K` )
      exp = `K (class pool)` ).
  ENDMETHOD.

  METHOD abapgit_names.
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_describer=>abapgit_name( `/NS/CL_X` ) exp = `#ns#cl_x` ).
  ENDMETHOD.

ENDCLASS.

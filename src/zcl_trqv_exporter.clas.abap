"! <p class="shorttext synchronized">TRQ viewer: export sources and object list</p>
"! Exports the sources of a transport request with abapGit file names and
"! the object list as CSV to the frontend.
CLASS zcl_trqv_exporter DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_file,
        filename TYPE string,
        lines    TYPE string_table,
      END OF ty_file,
      ty_files TYPE STANDARD TABLE OF ty_file WITH DEFAULT KEY.

    METHODS constructor
      IMPORTING
        !io_describer TYPE REF TO zcl_trqv_describer.

    "! Source files of all objects with abapGit file names
    METHODS source_files
      RETURNING
        VALUE(rt_files) TYPE ty_files.

    "! Object list as CSV (separator ;)
    METHODS object_list_csv
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! Download files to a frontend directory (UTF-8)
    METHODS download
      IMPORTING
        !iv_directory   TYPE string
        !it_files       TYPE ty_files
      RETURNING
        VALUE(rv_count) TYPE i
      RAISING
        zcx_trqv_error.

    CLASS-METHODS csv_field
      IMPORTING
        !iv_value       TYPE string
      RETURNING
        VALUE(rv_field) TYPE string.

  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA mo_describer TYPE REF TO zcl_trqv_describer.
ENDCLASS.



CLASS zcl_trqv_exporter IMPLEMENTATION.


  METHOD constructor.
    mo_describer = io_describer.
  ENDMETHOD.


  METHOD source_files.
    DATA ls_request TYPE zif_trqv_types=>ty_request.
    DATA lt_sources TYPE zif_trqv_types=>ty_sources.
    DATA ls_file TYPE ty_file.
    FIELD-SYMBOLS <ls_object> TYPE zif_trqv_types=>ty_object.
    FIELD-SYMBOLS <ls_source> TYPE zif_trqv_types=>ty_source.

    ls_request = mo_describer->get_request( ).
    LOOP AT ls_request-objects ASSIGNING <ls_object> WHERE has_data = abap_true.
      lt_sources = mo_describer->sources( <ls_object> ).
      LOOP AT lt_sources ASSIGNING <ls_source> WHERE filename IS NOT INITIAL.
        READ TABLE rt_files WITH KEY filename = <ls_source>-filename TRANSPORTING NO FIELDS.
        IF sy-subrc = 0.
          " same object in the request more than once: keep the first
          CONTINUE.
        ENDIF.
        ls_file-filename = <ls_source>-filename.
        ls_file-lines = <ls_source>-lines.
        APPEND ls_file TO rt_files.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD object_list_csv.
    DATA ls_request TYPE zif_trqv_types=>ty_request.
    DATA lv_deletion TYPE string.
    FIELD-SYMBOLS <ls_object> TYPE zif_trqv_types=>ty_object.

    ls_request = mo_describer->get_request( ).
    APPEND `Position;PGMID;Object;Name;Description;Package;Author;Source system;Deletion;Object data` TO rt_lines.
    LOOP AT ls_request-objects ASSIGNING <ls_object>.
      IF mo_describer->is_deletion( <ls_object> ) = abap_true.
        lv_deletion = `X`.
      ELSE.
        lv_deletion = ``.
      ENDIF.
      APPEND |{ <ls_object>-pos };{ csv_field( <ls_object>-pgmid ) };{ csv_field( <ls_object>-object ) };|
          && |{ csv_field( <ls_object>-obj_name ) };{ csv_field( mo_describer->description( <ls_object> ) ) };|
          && |{ csv_field( zcl_trqv_parser=>get_value( it_values = <ls_object>-tadir iv_name = `DEVCLASS` ) ) };|
          && |{ csv_field( zcl_trqv_parser=>get_value( it_values = <ls_object>-tadir iv_name = `AUTHOR` ) ) };|
          && |{ csv_field( zcl_trqv_parser=>get_value( it_values = <ls_object>-tadir iv_name = `SRCSYSTEM` ) ) };|
          && |{ lv_deletion };{ <ls_object>-has_data }| TO rt_lines.
    ENDLOOP.
  ENDMETHOD.


  METHOD csv_field.
    rv_field = iv_value.
    IF rv_field CA ';"' OR rv_field CA cl_abap_char_utilities=>newline.
      REPLACE ALL OCCURRENCES OF `"` IN rv_field WITH `""`.
      rv_field = |"{ rv_field }"|.
    ENDIF.
  ENDMETHOD.


  METHOD download.
    DATA lv_separator TYPE c LENGTH 1.
    DATA lv_path TYPE string.
    DATA lv_directory TYPE string.
    DATA lt_lines TYPE string_table.
    FIELD-SYMBOLS <ls_file> TYPE ty_file.

    IF iv_directory IS INITIAL.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-invalid_path
                             iv_text   = `No target directory given` ).
    ENDIF.

    cl_gui_frontend_services=>get_file_separator(
      CHANGING
        file_separator = lv_separator
      EXCEPTIONS
        OTHERS         = 1 ).
    IF sy-subrc <> 0 OR lv_separator IS INITIAL.
      lv_separator = '\'.
    ENDIF.
    lv_directory = iv_directory.
    IF substring( val = lv_directory off = strlen( lv_directory ) - 1 len = 1 ) = lv_separator.
      lv_directory = substring( val = lv_directory off = 0 len = strlen( lv_directory ) - 1 ).
    ENDIF.

    LOOP AT it_files ASSIGNING <ls_file>.
      lv_path = |{ lv_directory }{ lv_separator }{ <ls_file>-filename }|.
      lt_lines = <ls_file>-lines.
      cl_gui_frontend_services=>gui_download(
        EXPORTING
          filename = lv_path
          filetype = 'ASC'
          codepage = '4110'
        CHANGING
          data_tab = lt_lines
        EXCEPTIONS
          OTHERS   = 1 ).
      IF sy-subrc <> 0.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-other
                               iv_text   = |File { lv_path } could not be written| ).
      ENDIF.
      rv_count = rv_count + 1.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

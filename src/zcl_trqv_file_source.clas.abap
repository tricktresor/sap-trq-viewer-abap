"! <p class="shorttext synchronized">TRQ viewer: read transport files</p>
"! Reads files from the application server or the frontend, finds the
"! cofile for a data file and vice versa, builds file names from a request
"! number. Only reads, never writes.
CLASS zcl_trqv_file_source DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS:
      BEGIN OF c_location,
        server   TYPE c LENGTH 1 VALUE 'S',
        frontend TYPE c LENGTH 1 VALUE 'F',
      END OF c_location.

    TYPES:
      BEGIN OF ty_pair,
        data_file   TYPE string,
        cofile_file TYPE string,
        trkorr      TYPE string,
      END OF ty_pair.

    "! @parameter iv_location | S = application server, F = frontend
    "! @parameter iv_logical_file | optional logical file name for path validation (FILE_VALIDATE_NAME)
    METHODS constructor
      IMPORTING
        !iv_location     TYPE c
        !iv_logical_file TYPE string OPTIONAL.

    METHODS read
      IMPORTING
        !iv_path       TYPE string
      RETURNING
        VALUE(rv_data) TYPE xstring
      RAISING
        zcx_trqv_error.

    METHODS exists
      IMPORTING
        !iv_path         TYPE string
      RETURNING
        VALUE(rv_exists) TYPE abap_bool.

    "! Data file and cofile for a given file (R... or K...)
    METHODS resolve_pair
      IMPORTING
        !iv_path       TYPE string
      RETURNING
        VALUE(rs_pair) TYPE ty_pair
      RAISING
        zcx_trqv_error.

    "! Data file and cofile in the transport directory for a request number
    METHODS pair_for_request
      IMPORTING
        !iv_trkorr     TYPE string
        !iv_trans_dir  TYPE string
      RETURNING
        VALUE(rs_pair) TYPE ty_pair
      RAISING
        zcx_trqv_error.

    "! Candidate paths for the partner file (same and neighbour directory)
    CLASS-METHODS partner_candidates
      IMPORTING
        !iv_path        TYPE string
      RETURNING
        VALUE(rt_paths) TYPE string_table.

    "! File names R900123.DEV / K900123.DEV for DEVK900123
    CLASS-METHODS file_names_for_request
      IMPORTING
        !iv_trkorr      TYPE string
      EXPORTING
        !ev_data_name   TYPE string
        !ev_cofile_name TYPE string
      RAISING
        zcx_trqv_error.

    "! Request number from a file name (R900123.DEV -> DEVK900123)
    CLASS-METHODS request_from_file_name
      IMPORTING
        !iv_path         TYPE string
      RETURNING
        VALUE(rv_trkorr) TYPE string.

    "! Transport directory from profile parameter DIR_TRANS
    CLASS-METHODS default_trans_dir
      RETURNING
        VALUE(rv_dir) TYPE string.

    CLASS-METHODS split_path
      IMPORTING
        !iv_path      TYPE string
      EXPORTING
        !ev_directory TYPE string
        !ev_file      TYPE string
        !ev_separator TYPE string.

  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA mv_location TYPE c LENGTH 1.
    DATA mv_logical_file TYPE string.

    METHODS read_server
      IMPORTING
        !iv_path       TYPE string
      RETURNING
        VALUE(rv_data) TYPE xstring
      RAISING
        zcx_trqv_error.
    METHODS read_frontend
      IMPORTING
        !iv_path       TYPE string
      RETURNING
        VALUE(rv_data) TYPE xstring
      RAISING
        zcx_trqv_error.
    METHODS check_server_path
      IMPORTING
        !iv_path TYPE string
      RAISING
        zcx_trqv_error.
    METHODS check_authority
      IMPORTING
        !iv_path TYPE string
      RAISING
        zcx_trqv_error.
ENDCLASS.



CLASS zcl_trqv_file_source IMPLEMENTATION.


  METHOD constructor.
    mv_location = iv_location.
    mv_logical_file = iv_logical_file.
  ENDMETHOD.


  METHOD read.
    IF iv_path IS INITIAL.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-file_not_found
                             iv_text   = `No file name given` ).
    ENDIF.
    IF mv_location = c_location-frontend.
      rv_data = read_frontend( iv_path ).
    ELSE.
      rv_data = read_server( iv_path ).
    ENDIF.
  ENDMETHOD.


  METHOD check_server_path.
    DATA lv_physical TYPE c LENGTH 200.
    DATA lv_logical TYPE c LENGTH 60.

    " no directory traversal
    IF iv_path CS '..'.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-invalid_path
                             iv_text   = |Path { iv_path } must not contain ".."| ).
    ENDIF.

    " optional: path must belong to a logical file name / path
    IF mv_logical_file IS NOT INITIAL.
      lv_logical = mv_logical_file.
      lv_physical = iv_path.
      CALL FUNCTION 'FILE_VALIDATE_NAME'
        EXPORTING
          logical_filename  = lv_logical
        CHANGING
          physical_filename = lv_physical
        EXCEPTIONS
          OTHERS            = 1.
      IF sy-subrc <> 0.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-invalid_path
                               iv_text   = |Path { iv_path } is not allowed for logical file name { mv_logical_file }| ).
      ENDIF.
    ENDIF.

    check_authority( iv_path ).
  ENDMETHOD.


  METHOD check_authority.
    DATA lv_program TYPE authb-program.
    DATA lv_activity TYPE authb-actvt VALUE 'READ'.
    DATA lv_filename TYPE authb-filename.

    " authorization S_DATASET
    lv_program = sy-cprog.
    lv_filename = iv_path.
    CALL FUNCTION 'AUTHORITY_CHECK_DATASET'
      EXPORTING
        program          = lv_program
        activity         = lv_activity
        filename         = lv_filename
      EXCEPTIONS
        no_authority     = 1
        activity_unknown = 2
        OTHERS           = 3.
    IF sy-subrc <> 0.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-no_authority
                             iv_text   = |No authorization to read file { iv_path } (S_DATASET)| ).
    ENDIF.
  ENDMETHOD.


  METHOD read_server.
    DATA lv_message TYPE c LENGTH 200.
    DATA lv_path TYPE string.

    check_server_path( iv_path ).
    lv_path = iv_path.

    TRY.
        OPEN DATASET lv_path FOR INPUT IN BINARY MODE MESSAGE lv_message.
        IF sy-subrc <> 0.
          zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-file_not_found
                                 iv_text   = |File { iv_path } cannot be opened: { condense( lv_message ) }| ).
        ENDIF.
        READ DATASET lv_path INTO rv_data.
        CLOSE DATASET lv_path.
      CATCH cx_sy_file_access_error INTO DATA(lx_file).
        CLOSE DATASET lv_path.
        zcx_trqv_error=>raise( iv_reason   = zcx_trqv_error=>c_reason-file_not_found
                               iv_text     = |File { iv_path } cannot be read|
                               ix_previous = lx_file ).
    ENDTRY.
  ENDMETHOD.


  METHOD read_frontend.
    DATA lt_data TYPE solix_tab.
    DATA lv_length TYPE i.
    DATA lv_line TYPE xstring.
    DATA lv_rest TYPE i.

    FIELD-SYMBOLS <ls_line> TYPE solix.

    cl_gui_frontend_services=>gui_upload(
      EXPORTING
        filename   = iv_path
        filetype   = 'BIN'
      IMPORTING
        filelength = lv_length
      CHANGING
        data_tab   = lt_data
      EXCEPTIONS
        OTHERS     = 1 ).
    IF sy-subrc <> 0.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-file_not_found
                             iv_text   = |File { iv_path } cannot be uploaded| ).
    ENDIF.

    lv_rest = lv_length.
    LOOP AT lt_data ASSIGNING <ls_line>.
      IF lv_rest <= 0.
        EXIT.
      ENDIF.
      IF lv_rest >= 255.
        lv_line = <ls_line>-line.
      ELSE.
        lv_line = <ls_line>-line(lv_rest).
      ENDIF.
      CONCATENATE rv_data lv_line INTO rv_data IN BYTE MODE.
      lv_rest = lv_rest - 255.
    ENDLOOP.
  ENDMETHOD.


  METHOD exists.
    DATA lv_path TYPE string.

    IF iv_path IS INITIAL.
      RETURN.
    ENDIF.
    IF mv_location = c_location-frontend.
      cl_gui_frontend_services=>file_exist(
        EXPORTING
          file   = iv_path
        RECEIVING
          result = rv_exists
        EXCEPTIONS
          OTHERS = 1 ).
      IF sy-subrc <> 0.
        rv_exists = abap_false.
      ENDIF.
    ELSE.
      TRY.
          check_server_path( iv_path ).
        CATCH zcx_trqv_error.
          RETURN.
      ENDTRY.
      lv_path = iv_path.
      TRY.
          OPEN DATASET lv_path FOR INPUT IN BINARY MODE.
          IF sy-subrc = 0.
            rv_exists = abap_true.
            CLOSE DATASET lv_path.
          ENDIF.
        CATCH cx_sy_file_access_error.
          rv_exists = abap_false.
      ENDTRY.
    ENDIF.
  ENDMETHOD.


  METHOD resolve_pair.
    DATA lv_dir TYPE string.
    DATA lv_file TYPE string.
    DATA lv_sep TYPE string.
    DATA lv_first TYPE c LENGTH 1.
    DATA lv_candidate TYPE string.

    split_path( EXPORTING iv_path      = iv_path
                IMPORTING ev_directory = lv_dir
                          ev_file      = lv_file
                          ev_separator = lv_sep ).
    lv_first = lv_file.
    TRANSLATE lv_first TO UPPER CASE.

    IF lv_first = 'K'.
      rs_pair-cofile_file = iv_path.
    ELSE.
      rs_pair-data_file = iv_path.
    ENDIF.
    rs_pair-trkorr = request_from_file_name( iv_path ).

    LOOP AT partner_candidates( iv_path ) INTO lv_candidate.
      IF exists( lv_candidate ) = abap_true.
        IF lv_first = 'K'.
          rs_pair-data_file = lv_candidate.
        ELSE.
          rs_pair-cofile_file = lv_candidate.
        ENDIF.
        EXIT.
      ENDIF.
    ENDLOOP.

    IF rs_pair-data_file IS INITIAL.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-file_not_found
                             iv_text   = |Data file for cofile { iv_path } not found| ).
    ENDIF.
  ENDMETHOD.


  METHOD pair_for_request.
    DATA lv_data_name TYPE string.
    DATA lv_cofile_name TYPE string.
    DATA lv_dir TYPE string.
    DATA lv_sep TYPE string.
    DATA lv_len TYPE i.

    file_names_for_request( EXPORTING iv_trkorr      = iv_trkorr
                            IMPORTING ev_data_name   = lv_data_name
                                      ev_cofile_name = lv_cofile_name ).
    lv_dir = iv_trans_dir.
    IF lv_dir IS INITIAL.
      lv_dir = default_trans_dir( ).
    ENDIF.
    IF lv_dir CA '\'.
      lv_sep = `\`.
    ELSE.
      lv_sep = `/`.
    ENDIF.
    lv_len = strlen( lv_dir ).
    IF lv_len > 0 AND substring( val = lv_dir off = lv_len - 1 len = 1 ) = lv_sep.
      lv_dir = substring( val = lv_dir off = 0 len = lv_len - 1 ).
    ENDIF.

    rs_pair-trkorr = to_upper( iv_trkorr ).
    rs_pair-data_file = |{ lv_dir }{ lv_sep }data{ lv_sep }{ lv_data_name }|.
    rs_pair-cofile_file = |{ lv_dir }{ lv_sep }cofiles{ lv_sep }{ lv_cofile_name }|.
    IF exists( rs_pair-data_file ) = abap_false.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-file_not_found
                             iv_text   = |Data file { rs_pair-data_file } not found or not readable| ).
    ENDIF.
    IF exists( rs_pair-cofile_file ) = abap_false.
      CLEAR rs_pair-cofile_file.
    ENDIF.
  ENDMETHOD.


  METHOD partner_candidates.
    DATA lv_dir TYPE string.
    DATA lv_file TYPE string.
    DATA lv_sep TYPE string.
    DATA lv_first TYPE c LENGTH 1.
    DATA lv_partner_first TYPE c LENGTH 1.
    DATA lv_partner TYPE string.
    DATA lv_parent TYPE string.
    DATA lv_own_dir TYPE string.
    DATA lv_neighbour TYPE string.
    DATA lv_neighbour_upper TYPE string.

    split_path( EXPORTING iv_path      = iv_path
                IMPORTING ev_directory = lv_dir
                          ev_file      = lv_file
                          ev_separator = lv_sep ).
    IF lv_file IS INITIAL.
      RETURN.
    ENDIF.

    " keep upper/lower case of the prefix R/K
    lv_first = lv_file.
    CASE lv_first.
      WHEN 'R'.
        lv_partner_first = 'K'.
        lv_neighbour = `cofiles`.
      WHEN 'r'.
        lv_partner_first = 'k'.
        lv_neighbour = `cofiles`.
      WHEN 'K'.
        lv_partner_first = 'R'.
        lv_neighbour = `data`.
      WHEN 'k'.
        lv_partner_first = 'r'.
        lv_neighbour = `data`.
      WHEN OTHERS.
        RETURN.
    ENDCASE.
    lv_partner = |{ lv_partner_first }{ substring( val = lv_file off = 1 ) }|.

    " same directory
    IF lv_dir IS INITIAL.
      APPEND lv_partner TO rt_paths.
    ELSE.
      APPEND |{ lv_dir }{ lv_sep }{ lv_partner }| TO rt_paths.
    ENDIF.

    " neighbour directory ../cofiles or ../data (built without "..")
    split_path( EXPORTING iv_path      = lv_dir
                IMPORTING ev_directory = lv_parent
                          ev_file      = lv_own_dir ).
    IF lv_own_dir IS NOT INITIAL.
      APPEND |{ lv_parent }{ lv_sep }{ lv_neighbour }{ lv_sep }{ lv_partner }| TO rt_paths.
      lv_neighbour_upper = to_upper( lv_neighbour ).
      IF lv_own_dir CO 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.
        APPEND |{ lv_parent }{ lv_sep }{ lv_neighbour_upper }{ lv_sep }{ lv_partner }| TO rt_paths.
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD file_names_for_request.
    DATA lv_trkorr TYPE string.
    DATA lv_sid TYPE string.
    DATA lv_number TYPE string.

    lv_trkorr = to_upper( condense( iv_trkorr ) ).
    IF strlen( lv_trkorr ) < 5 OR substring( val = lv_trkorr off = 3 len = 1 ) <> `K`.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-invalid_path
                             iv_text   = |{ iv_trkorr } is not a valid request number (e.g. DEVK900123)| ).
    ENDIF.
    lv_sid = substring( val = lv_trkorr off = 0 len = 3 ).
    lv_number = substring( val = lv_trkorr off = 4 ).
    ev_data_name = |R{ lv_number }.{ lv_sid }|.
    ev_cofile_name = |K{ lv_number }.{ lv_sid }|.
  ENDMETHOD.


  METHOD request_from_file_name.
    DATA lv_file TYPE string.
    DATA lv_number TYPE string.
    DATA lv_sid TYPE string.

    split_path( EXPORTING iv_path = iv_path
                IMPORTING ev_file = lv_file ).
    lv_file = to_upper( lv_file ).
    IF strlen( lv_file ) < 6 OR lv_file NS '.'.
      RETURN.
    ENDIF.
    SPLIT substring( val = lv_file off = 1 ) AT '.' INTO lv_number lv_sid.
    IF strlen( lv_sid ) = 3.
      rv_trkorr = |{ lv_sid }K{ lv_number }|.
    ENDIF.
  ENDMETHOD.


  METHOD default_trans_dir.
    DATA lv_value TYPE c LENGTH 255.

    rv_dir = `/usr/sap/trans`.
    TRY.
        CALL METHOD ('CL_SPFL_PROFILE_PARAMETER')=>('GET_VALUE')
          EXPORTING
            name  = 'DIR_TRANS'
          IMPORTING
            value = lv_value.
        IF lv_value IS NOT INITIAL.
          rv_dir = condense( lv_value ).
        ENDIF.
      CATCH cx_root ##CATCH_ALL ##NO_HANDLER.
        " keep default
    ENDTRY.
  ENDMETHOD.


  METHOD split_path.
    DATA lv_len TYPE i.
    DATA lv_idx TYPE i.
    DATA lv_char TYPE c LENGTH 1.

    CLEAR: ev_directory, ev_file, ev_separator.
    IF iv_path CA '\'.
      ev_separator = `\`.
    ELSE.
      ev_separator = `/`.
    ENDIF.

    lv_len = strlen( iv_path ).
    lv_idx = lv_len - 1.
    WHILE lv_idx >= 0.
      lv_char = iv_path+lv_idx(1).
      IF lv_char = '/' OR lv_char = '\'.
        EXIT.
      ENDIF.
      lv_idx = lv_idx - 1.
    ENDWHILE.

    IF lv_idx < 0.
      ev_file = iv_path.
    ELSE.
      ev_directory = substring( val = iv_path off = 0 len = lv_idx ).
      ev_file = substring( val = iv_path off = lv_idx + 1 ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.

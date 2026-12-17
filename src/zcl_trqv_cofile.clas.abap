"! <p class="shorttext synchronized">TRQ viewer: cofile reader</p>
"! Reads the cofile (K*.SID): header line and import steps.
CLASS zcl_trqv_cofile DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CLASS-METHODS parse
      IMPORTING
        !iv_data         TYPE xstring
      RETURNING
        VALUE(rs_cofile) TYPE zif_trqv_types=>ty_cofile.

    CLASS-METHODS parse_lines
      IMPORTING
        !it_lines        TYPE string_table
      RETURNING
        VALUE(rs_cofile) TYPE zif_trqv_types=>ty_cofile.

    "! Text of an import step (E, H, A, ...); unknown steps give '?'
    CLASS-METHODS step_text
      IMPORTING
        !iv_step       TYPE string
      RETURNING
        VALUE(rv_text) TYPE string.

  PROTECTED SECTION.
  PRIVATE SECTION.
    CLASS-METHODS is_digits
      IMPORTING
        !iv_text         TYPE string
        !iv_length       TYPE i
      RETURNING
        VALUE(rv_result) TYPE abap_bool.
ENDCLASS.



CLASS zcl_trqv_cofile IMPLEMENTATION.


  METHOD parse.
    DATA lo_conv TYPE REF TO cl_abap_conv_in_ce.
    DATA lv_text TYPE string.
    DATA lv_bytes TYPE xstring.
    DATA lt_lines TYPE string_table.

    IF iv_data IS INITIAL.
      RETURN.
    ENDIF.

    " ISO-8859-1, NUL bytes removed
    lv_bytes = iv_data.
    REPLACE ALL OCCURRENCES OF CONV xstring( '00' ) IN lv_bytes WITH CONV xstring( '' ) IN BYTE MODE.
    TRY.
        lo_conv = cl_abap_conv_in_ce=>create( encoding = '1100' ignore_cerr = abap_true replacement = '#' ).
        lo_conv->convert( EXPORTING input = lv_bytes IMPORTING data = lv_text ).
      CATCH cx_root ##CATCH_ALL.
        RETURN.
    ENDTRY.

    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf IN lv_text WITH cl_abap_char_utilities=>newline.
    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf(1) IN lv_text WITH cl_abap_char_utilities=>newline.
    SPLIT lv_text AT cl_abap_char_utilities=>newline INTO TABLE lt_lines.
    rs_cofile = parse_lines( lt_lines ).
  ENDMETHOD.


  METHOD parse_lines.
    DATA lt_words TYPE string_table.
    DATA lv_line TYPE string.
    DATA lv_count TYPE i.
    DATA lv_idx TYPE i.
    DATA ls_step TYPE zif_trqv_types=>ty_cofile_step.
    DATA lv_word TYPE string.

    rs_cofile-found = abap_true.
    LOOP AT it_lines INTO lv_line.
      lv_line = condense( lv_line ).
      IF lv_line IS INITIAL.
        CONTINUE.
      ENDIF.
      IF rs_cofile-header IS INITIAL.
        rs_cofile-header = lv_line.
        CONTINUE.
      ENDIF.

      " step line: SID step RC timestamp host user
      SPLIT lv_line AT space INTO TABLE lt_words.
      lv_count = lines( lt_words ).
      IF lv_count < 4.
        CONTINUE.
      ENDIF.
      IF strlen( lt_words[ 1 ] ) <> 3
          OR is_digits( iv_text = lt_words[ 3 ] iv_length = 4 ) = abap_false
          OR is_digits( iv_text = lt_words[ 4 ] iv_length = 14 ) = abap_false.
        CONTINUE.
      ENDIF.

      CLEAR ls_step.
      ls_step-sid = lt_words[ 1 ].
      ls_step-step = lt_words[ 2 ].
      ls_step-step_text = step_text( ls_step-step ).
      ls_step-rc = lt_words[ 3 ].
      ls_step-timestamp = lt_words[ 4 ].
      lv_idx = 5.
      WHILE lv_idx <= lv_count.
        lv_word = lt_words[ lv_idx ].
        IF ls_step-rest IS INITIAL.
          ls_step-rest = lv_word.
        ELSE.
          ls_step-rest = |{ ls_step-rest } { lv_word }|.
        ENDIF.
        lv_idx = lv_idx + 1.
      ENDWHILE.
      APPEND ls_step TO rs_cofile-steps.
    ENDLOOP.
  ENDMETHOD.


  METHOD step_text.
    CASE iv_step.
      WHEN 'E'.
        rv_text = `Export`.
      WHEN 'H'.
        rv_text = `Dictionary import`.
      WHEN 'A'.
        rv_text = `Dictionary activation`.
      WHEN 'M'.
        rv_text = `Activation of lock objects`.
      WHEN 'I'.
        rv_text = `Main import`.
      WHEN 'V'.
        rv_text = `Versioning`.
      WHEN 'R'.
        rv_text = `After-import methods / XPRA`.
      WHEN 'G'.
        rv_text = `Generation`.
      WHEN 'X'.
        rv_text = `Export of application-defined objects`.
      WHEN 'D'.
        rv_text = `Import of application-defined objects`.
      WHEN 'P'.
        rv_text = `Test import`.
      WHEN 'S'.
        rv_text = `Distribution of DD objects`.
      WHEN 'N'.
        rv_text = `Conversion`.
      WHEN OTHERS.
        rv_text = `?`.
    ENDCASE.
  ENDMETHOD.


  METHOD is_digits.
    IF strlen( iv_text ) = iv_length AND iv_text CO '0123456789'.
      rv_result = abap_true.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

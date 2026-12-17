"! <p class="shorttext synchronized">TRQ viewer: error</p>
"! Raised for missing files, missing authorization, unknown file format,
"! unsupported compression (LZC) and decompression errors.
CLASS zcx_trqv_error DEFINITION
  PUBLIC
  INHERITING FROM cx_static_check
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS:
      BEGIN OF c_reason,
        file_not_found  TYPE string VALUE 'FILE_NOT_FOUND',
        no_authority    TYPE string VALUE 'NO_AUTHORITY',
        invalid_path    TYPE string VALUE 'INVALID_PATH',
        unknown_format  TYPE string VALUE 'UNKNOWN_FORMAT',
        lzc_unsupported TYPE string VALUE 'LZC_UNSUPPORTED',
        decompression   TYPE string VALUE 'DECOMPRESSION',
        truncated       TYPE string VALUE 'TRUNCATED',
        other           TYPE string VALUE 'OTHER',
      END OF c_reason.

    DATA mv_reason TYPE string READ-ONLY.
    DATA mv_text TYPE string READ-ONLY.

    METHODS constructor
      IMPORTING
        !textid   LIKE textid OPTIONAL
        !previous LIKE previous OPTIONAL
        !iv_reason TYPE string DEFAULT c_reason-other
        !iv_text   TYPE string OPTIONAL.

    "! Raise an error with reason and text
    CLASS-METHODS raise
      IMPORTING
        !iv_reason  TYPE string DEFAULT c_reason-other
        !iv_text    TYPE string
        !ix_previous TYPE REF TO cx_root OPTIONAL
      RAISING
        zcx_trqv_error.

    METHODS if_message~get_text REDEFINITION.
    METHODS if_message~get_longtext REDEFINITION.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcx_trqv_error IMPLEMENTATION.


  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( textid = textid previous = previous ).
    mv_reason = iv_reason.
    mv_text = iv_text.
  ENDMETHOD.


  METHOD raise.
    RAISE EXCEPTION TYPE zcx_trqv_error
      EXPORTING
        iv_reason = iv_reason
        iv_text   = iv_text
        previous  = ix_previous.
  ENDMETHOD.


  METHOD if_message~get_text.
    IF mv_text IS NOT INITIAL.
      result = mv_text.
    ELSEIF previous IS BOUND.
      result = previous->get_text( ).
    ELSE.
      result = super->if_message~get_text( ).
    ENDIF.
  ENDMETHOD.


  METHOD if_message~get_longtext.
    result = if_message~get_text( ).
    IF previous IS BOUND.
      result = |{ result } ({ previous->get_text( ) })|.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

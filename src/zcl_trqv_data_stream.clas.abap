"! <p class="shorttext synchronized">TRQ viewer: blocks of a data file</p>
"! Reads the file header and the compressed blocks of a transport data
"! file (R*.SID) and returns the decompressed blocks one after another.
"! Records may span block boundaries; the caller concatenates.
CLASS zcl_trqv_data_stream DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    DATA mv_blocks TYPE i READ-ONLY.
    DATA mv_bytes_packed TYPE i READ-ONLY.
    DATA mv_bytes_unpacked TYPE i READ-ONLY.

    METHODS constructor
      IMPORTING
        !iv_file         TYPE xstring
        !io_decompressor TYPE REF TO zcl_trqv_lzh_decompressor OPTIONAL
      RAISING
        zcx_trqv_error.

    "! Next decompressed block; initial at end of file
    METHODS next_block
      RETURNING
        VALUE(rv_block) TYPE xstring
      RAISING
        zcx_trqv_error.

    "! Read 4 bytes big endian as signed integer
    CLASS-METHODS read_int4_be
      IMPORTING
        !iv_data        TYPE xstring
        !iv_offset      TYPE i
      RETURNING
        VALUE(rv_value) TYPE i.

    "! Read 4 bytes little endian as signed integer
    CLASS-METHODS read_int4_le
      IMPORTING
        !iv_data        TYPE xstring
        !iv_offset      TYPE i
      RETURNING
        VALUE(rv_value) TYPE i.

  PROTECTED SECTION.
  PRIVATE SECTION.
    CONSTANTS c_magic TYPE x LENGTH 2 VALUE '1F9D'.
    CONSTANTS c_space TYPE x LENGTH 1 VALUE '20'.

    DATA mv_file TYPE xstring.
    DATA mv_len TYPE i.
    DATA mv_pos TYPE i.
    DATA mo_decompressor TYPE REF TO zcl_trqv_lzh_decompressor.
ENDCLASS.



CLASS zcl_trqv_data_stream IMPLEMENTATION.


  METHOD constructor.
    DATA lv_header_len TYPE i.

    mv_file = iv_file.
    mv_len = xstrlen( iv_file ).
    IF io_decompressor IS BOUND.
      mo_decompressor = io_decompressor.
    ELSE.
      CREATE OBJECT mo_decompressor.
    ENDIF.

    IF mv_len < 4.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-unknown_format
                             iv_text   = `File too short for a transport data file` ).
    ENDIF.
    lv_header_len = read_int4_be( iv_data = mv_file iv_offset = 0 ).
    IF lv_header_len < 4 OR lv_header_len > mv_len.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-unknown_format
                             iv_text   = |Invalid file header length { lv_header_len }| ).
    ENDIF.
    mv_pos = lv_header_len.
  ENDMETHOD.


  METHOD next_block.
    DATA lv_block_len TYPE i.
    DATA lv_expected TYPE i.
    DATA lv_version TYPE x LENGTH 1.
    DATA lv_algorithm TYPE i.
    DATA lv_magic TYPE x LENGTH 2.
    DATA lv_byte TYPE x LENGTH 1.
    DATA lv_data TYPE xstring.
    DATA lv_data_len TYPE i.
    DATA lv_offset TYPE i.

    DO.
      " less than 16 bytes left: end of file
      IF mv_len - mv_pos < 16.
        RETURN.
      ENDIF.

      lv_block_len = read_int4_be( iv_data = mv_file iv_offset = mv_pos ).
      IF lv_block_len < 16.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-unknown_format
                               iv_text   = |Invalid block length { lv_block_len } at offset { mv_pos }| ).
      ENDIF.
      IF mv_pos + lv_block_len > mv_len.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-truncated
                               iv_text   = |File is truncated: block at offset { mv_pos } needs { lv_block_len } bytes, { mv_len - mv_pos } available| ).
      ENDIF.

      lv_offset = mv_pos + 13.
      lv_magic = mv_file+lv_offset(2).
      IF lv_magic <> c_magic.
        lv_offset = mv_pos + 4.
        lv_byte = mv_file+lv_offset(1).
        IF lv_byte = c_space.
          " another header record: skip
          mv_pos = mv_pos + lv_block_len.
          CONTINUE.
        ENDIF.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-unknown_format
                               iv_text   = |Unknown block format at offset { mv_pos } (magic 1F9D missing)| ).
      ENDIF.

      lv_offset = mv_pos + 12.
      lv_version = mv_file+lv_offset(1).
      lv_algorithm = lv_version.
      lv_algorithm = lv_algorithm MOD 16.
      IF lv_algorithm = 1.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-lzc_unsupported
                               iv_text   = `File uses LZC compression (old format), only LZH is supported` ).
      ELSEIF lv_algorithm <> 2.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-unknown_format
                               iv_text   = |Unknown compression algorithm { lv_algorithm } at offset { mv_pos }| ).
      ENDIF.

      lv_expected = read_int4_le( iv_data = mv_file iv_offset = mv_pos + 8 ).
      lv_offset = mv_pos + 16.
      lv_data_len = lv_block_len - 16.
      lv_data = mv_file+lv_offset(lv_data_len).

      rv_block = mo_decompressor->decompress( iv_data = lv_data iv_expected_length = lv_expected ).

      mv_blocks = mv_blocks + 1.
      mv_bytes_packed = mv_bytes_packed + lv_block_len.
      mv_bytes_unpacked = mv_bytes_unpacked + xstrlen( rv_block ).
      mv_pos = mv_pos + lv_block_len.
      RETURN.
    ENDDO.
  ENDMETHOD.


  METHOD read_int4_be.
    DATA lv_x4 TYPE x LENGTH 4.

    lv_x4 = iv_data+iv_offset(4).
    " x -> i interprets the bytes big endian and signed (platform independent)
    rv_value = lv_x4.
  ENDMETHOD.


  METHOD read_int4_le.
    DATA lv_x4 TYPE x LENGTH 4.
    DATA lv_rev TYPE x LENGTH 4.
    DATA lv_from TYPE i.
    DATA lv_to TYPE i.

    lv_x4 = iv_data+iv_offset(4).
    DO 4 TIMES.
      lv_from = sy-index - 1.
      lv_to = 4 - sy-index.
      lv_rev+lv_to(1) = lv_x4+lv_from(1).
    ENDDO.
    rv_value = lv_rev.
  ENDMETHOD.
ENDCLASS.

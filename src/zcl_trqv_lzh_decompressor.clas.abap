"! <p class="shorttext synchronized">TRQ viewer: SAP LZH block decompressor</p>
"! SAP LZH = raw deflate stream (RFC 1951) after a short bit prefix:
"! the lowest 2 bits of the first byte give n, 2 + n bits are skipped.
"! Strategy: CL_ABAP_GZIP first (raw stream, then with zlib header),
"! own inflate (ZCL_TRQV_INFLATE) as fallback. If CL_ABAP_GZIP fails once
"! while the own inflate works, it is not tried again (performance).
CLASS zcl_trqv_lzh_decompressor DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS:
      BEGIN OF c_mode,
        auto      TYPE c LENGTH 1 VALUE 'A',
        gzip_only TYPE c LENGTH 1 VALUE 'G',
        own_only  TYPE c LENGTH 1 VALUE 'O',
      END OF c_mode.

    DATA mv_used_gzip TYPE i READ-ONLY.
    DATA mv_used_own TYPE i READ-ONLY.

    METHODS constructor
      IMPORTING
        !iv_mode TYPE c DEFAULT c_mode-auto.

    "! Decompress the data part of one block (block offset 16 to block end)
    "! @parameter iv_data | compressed data incl. bit prefix
    "! @parameter iv_expected_length | length after decompression (block offset 8)
    METHODS decompress
      IMPORTING
        !iv_data            TYPE xstring
        !iv_expected_length TYPE i
      RETURNING
        VALUE(rv_result)    TYPE xstring
      RAISING
        zcx_trqv_error.

    "! Shift a byte string right by iv_bits bits (LSB first bit order)
    CLASS-METHODS shift_bits
      IMPORTING
        !iv_data         TYPE xstring
        !iv_bits         TYPE i
      RETURNING
        VALUE(rv_result) TYPE xstring.

  PROTECTED SECTION.
  PRIVATE SECTION.
    TYPES ty_ints TYPE STANDARD TABLE OF i WITH DEFAULT KEY.

    DATA mv_mode TYPE c LENGTH 1.
    DATA mv_gzip_disabled TYPE abap_bool.

    METHODS try_gzip
      IMPORTING
        !iv_data            TYPE xstring
        !iv_expected_length TYPE i
      RETURNING
        VALUE(rv_result)    TYPE xstring.
    METHODS try_own
      IMPORTING
        !iv_data            TYPE xstring
        !iv_bit_offset      TYPE i
        !iv_expected_length TYPE i
      EXPORTING
        !ev_result          TYPE xstring
        !ev_error           TYPE string.
ENDCLASS.



CLASS zcl_trqv_lzh_decompressor IMPLEMENTATION.


  METHOD constructor.
    mv_mode = iv_mode.
    IF mv_mode = c_mode-own_only.
      mv_gzip_disabled = abap_true.
    ENDIF.
  ENDMETHOD.


  METHOD decompress.
    DATA lt_shifts TYPE ty_ints.
    DATA lv_first TYPE x LENGTH 1.
    DATA lv_first_int TYPE i.
    DATA lv_shift TYPE i.
    DATA lv_error TYPE string.
    DATA lv_gzip_failed TYPE abap_bool.

    IF iv_data IS INITIAL.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-decompression
                             iv_text   = `Empty compressed block` ).
    ENDIF.

    lv_first = iv_data(1).
    lv_first_int = lv_first.
    lv_shift = 2 + lv_first_int MOD 4.

    " computed shift first, then the fallback order of the Java reference
    APPEND lv_shift TO lt_shifts.
    LOOP AT VALUE ty_ints( ( 2 ) ( 3 ) ( 4 ) ( 5 ) ( 0 ) ( 1 ) ( 6 ) ( 7 ) ) INTO lv_shift.
      IF lv_shift <> lt_shifts[ 1 ].
        APPEND lv_shift TO lt_shifts.
      ENDIF.
    ENDLOOP.

    LOOP AT lt_shifts INTO lv_shift.
      IF mv_gzip_disabled = abap_false.
        rv_result = try_gzip( iv_data = shift_bits( iv_data = iv_data iv_bits = lv_shift )
                              iv_expected_length = iv_expected_length ).
        IF rv_result IS NOT INITIAL.
          mv_used_gzip = mv_used_gzip + 1.
          RETURN.
        ENDIF.
        lv_gzip_failed = abap_true.
      ENDIF.

      IF mv_mode <> c_mode-gzip_only.
        try_own( EXPORTING iv_data            = iv_data
                           iv_bit_offset      = lv_shift
                           iv_expected_length = iv_expected_length
                 IMPORTING ev_result          = rv_result
                           ev_error           = lv_error ).
        IF rv_result IS NOT INITIAL.
          mv_used_own = mv_used_own + 1.
          IF lv_gzip_failed = abap_true AND mv_used_gzip = 0.
            " CL_ABAP_GZIP does not accept the stream on this system
            mv_gzip_disabled = abap_true.
          ENDIF.
          RETURN.
        ENDIF.
      ENDIF.
    ENDLOOP.

    IF lv_error IS INITIAL.
      lv_error = `no method produced the expected length`.
    ENDIF.
    zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-decompression
                           iv_text   = |Block could not be decompressed: { lv_error }| ).
  ENDMETHOD.


  METHOD try_gzip.
    DATA lv_out TYPE xstring.
    DATA lv_len TYPE i.
    DATA lv_zlib TYPE xstring.
    DATA lv_header TYPE x LENGTH 2 VALUE '789C'.

    " 1st attempt: raw deflate stream
    TRY.
        cl_abap_gzip=>decompress_binary(
          EXPORTING gzip_in     = iv_data
          IMPORTING raw_out     = lv_out
                    raw_out_len = lv_len ).
        IF lv_len = iv_expected_length AND xstrlen( lv_out ) >= lv_len.
          rv_result = lv_out(lv_len).
          RETURN.
        ENDIF.
      CATCH cx_root ##CATCH_ALL ##NO_HANDLER.
        " try next variant
    ENDTRY.

    " 2nd attempt: with zlib header (Adler-32 checksum is missing)
    CONCATENATE lv_header iv_data INTO lv_zlib IN BYTE MODE.
    CLEAR: lv_out, lv_len.
    TRY.
        cl_abap_gzip=>decompress_binary(
          EXPORTING gzip_in     = lv_zlib
          IMPORTING raw_out     = lv_out
                    raw_out_len = lv_len ).
        IF lv_len = iv_expected_length AND xstrlen( lv_out ) >= lv_len.
          rv_result = lv_out(lv_len).
        ENDIF.
      CATCH cx_root ##CATCH_ALL ##NO_HANDLER.
        " fallback to own inflate
    ENDTRY.
  ENDMETHOD.


  METHOD try_own.
    DATA lx_error TYPE REF TO zcx_trqv_error.
    DATA lv_out TYPE xstring.

    CLEAR: ev_result, ev_error.
    TRY.
        lv_out = zcl_trqv_inflate=>inflate( iv_data       = iv_data
                                            iv_bit_offset = iv_bit_offset
                                            iv_max_length = iv_expected_length ).
        IF xstrlen( lv_out ) = iv_expected_length.
          ev_result = lv_out.
        ELSE.
          ev_error = |length { xstrlen( lv_out ) } instead of { iv_expected_length }|.
        ENDIF.
      CATCH zcx_trqv_error INTO lx_error.
        ev_error = lx_error->get_text( ).
    ENDTRY.
  ENDMETHOD.


  METHOD shift_bits.
    " new byte i = (byte[i] >> s) | (byte[i+1] << (8 - s)), limited to 8 bits
    DATA lt_low TYPE ty_ints.
    DATA lt_high TYPE ty_ints.
    DATA lr_buffer TYPE REF TO data.
    DATA lv_len TYPE i.
    DATA lv_pos TYPE i.
    DATA lv_fill TYPE i.
    DATA lv_x TYPE x LENGTH 1.
    DATA lv_cur TYPE i.
    DATA lv_next TYPE i.
    DATA lv_value TYPE i.
    DATA lv_div TYPE i.
    DATA lv_mul TYPE i.
    DATA lv_chunk TYPE xstring.
    FIELD-SYMBOLS <lv_buffer> TYPE x.

    IF iv_bits = 0 OR iv_data IS INITIAL.
      rv_result = iv_data.
      RETURN.
    ENDIF.

    lv_div = ipow( base = 2 exp = iv_bits ).
    lv_mul = ipow( base = 2 exp = 8 - iv_bits ).
    DO 256 TIMES.
      lv_value = sy-index - 1.
      APPEND lv_value DIV lv_div TO lt_low.
      APPEND ( lv_value * lv_mul ) MOD 256 TO lt_high.
    ENDDO.

    CREATE DATA lr_buffer TYPE x LENGTH 4096.
    ASSIGN lr_buffer->* TO <lv_buffer>.

    lv_len = xstrlen( iv_data ).
    lv_x = iv_data(1).
    lv_cur = lv_x.
    lv_pos = 0.
    lv_fill = 0.
    WHILE lv_pos < lv_len.
      lv_pos = lv_pos + 1.
      IF lv_pos < lv_len.
        lv_x = iv_data+lv_pos(1).
        lv_next = lv_x.
      ELSE.
        lv_next = 0.
      ENDIF.
      lv_value = lt_low[ lv_cur + 1 ] + lt_high[ lv_next + 1 ].
      lv_x = lv_value.
      <lv_buffer>+lv_fill(1) = lv_x.
      lv_fill = lv_fill + 1.
      IF lv_fill = 4096.
        lv_chunk = <lv_buffer>.
        CONCATENATE rv_result lv_chunk INTO rv_result IN BYTE MODE.
        lv_fill = 0.
      ENDIF.
      lv_cur = lv_next.
    ENDWHILE.
    IF lv_fill > 0.
      lv_chunk = <lv_buffer>(lv_fill).
      CONCATENATE rv_result lv_chunk INTO rv_result IN BYTE MODE.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

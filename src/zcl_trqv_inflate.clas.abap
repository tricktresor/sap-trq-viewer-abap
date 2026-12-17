"! <p class="shorttext synchronized">TRQ viewer: raw deflate decoder (RFC 1951)</p>
"! Decodes a raw deflate stream (no zlib or gzip header) in pure ABAP.
"! Used as fallback when CL_ABAP_GZIP does not accept the stream.
"! The stream may start at any bit position (SAP LZH bit prefix).
CLASS zcl_trqv_inflate DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE.

  PUBLIC SECTION.
    "! Inflate a raw deflate stream
    "! @parameter iv_data | compressed data
    "! @parameter iv_bit_offset | first bit of the deflate stream (LSB first)
    "! @parameter iv_max_length | stop with error if output gets longer (0 = no limit)
    "! @parameter rv_result | decompressed data
    CLASS-METHODS inflate
      IMPORTING
        !iv_data         TYPE xstring
        !iv_bit_offset   TYPE i DEFAULT 0
        !iv_max_length   TYPE i DEFAULT 0
      RETURNING
        VALUE(rv_result) TYPE xstring
      RAISING
        zcx_trqv_error.

  PROTECTED SECTION.
  PRIVATE SECTION.
    TYPES ty_ints TYPE STANDARD TABLE OF i WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_huffman,
        counts  TYPE ty_ints,
        symbols TYPE ty_ints,
      END OF ty_huffman.

    CLASS-DATA gt_pow2 TYPE ty_ints.
    CLASS-DATA gt_len_base TYPE ty_ints.
    CLASS-DATA gt_len_extra TYPE ty_ints.
    CLASS-DATA gt_dist_base TYPE ty_ints.
    CLASS-DATA gt_dist_extra TYPE ty_ints.
    CLASS-DATA gt_order TYPE ty_ints.
    CLASS-DATA gs_fixed_lit TYPE ty_huffman.
    CLASS-DATA gs_fixed_dist TYPE ty_huffman.
    CLASS-DATA gv_initialized TYPE abap_bool.

    DATA mt_in TYPE ty_ints.
    DATA mv_in_len TYPE i.
    DATA mv_in_pos TYPE i.
    DATA mv_bitbuf TYPE i.
    DATA mv_bitcnt TYPE i.
    DATA mt_out TYPE ty_ints.
    DATA mv_max_length TYPE i.

    CLASS-METHODS class_init.
    CLASS-METHODS construct
      IMPORTING
        !it_lengths       TYPE ty_ints
        !iv_from          TYPE i
        !iv_count         TYPE i
      RETURNING
        VALUE(rs_huffman) TYPE ty_huffman.

    METHODS constructor
      IMPORTING
        !iv_data       TYPE xstring
        !iv_bit_offset TYPE i
        !iv_max_length TYPE i
      RAISING
        zcx_trqv_error.
    METHODS run
      RAISING
        zcx_trqv_error.
    METHODS bits
      IMPORTING
        !iv_need        TYPE i
      RETURNING
        VALUE(rv_value) TYPE i
      RAISING
        zcx_trqv_error.
    METHODS decode
      IMPORTING
        !is_huffman      TYPE ty_huffman
      RETURNING
        VALUE(rv_symbol) TYPE i
      RAISING
        zcx_trqv_error.
    METHODS stored
      RAISING
        zcx_trqv_error.
    METHODS codes
      IMPORTING
        !is_lit  TYPE ty_huffman
        !is_dist TYPE ty_huffman
      RAISING
        zcx_trqv_error.
    METHODS dynamic
      RAISING
        zcx_trqv_error.
    METHODS check_length
      RAISING
        zcx_trqv_error.
    METHODS result
      RETURNING
        VALUE(rv_result) TYPE xstring.
    METHODS fail
      IMPORTING
        !iv_text TYPE string
      RAISING
        zcx_trqv_error.
ENDCLASS.



CLASS zcl_trqv_inflate IMPLEMENTATION.


  METHOD inflate.
    DATA lo_inflate TYPE REF TO zcl_trqv_inflate.

    class_init( ).
    CREATE OBJECT lo_inflate
      EXPORTING
        iv_data       = iv_data
        iv_bit_offset = iv_bit_offset
        iv_max_length = iv_max_length.
    lo_inflate->run( ).
    rv_result = lo_inflate->result( ).
  ENDMETHOD.


  METHOD class_init.
    DATA lt_lengths TYPE ty_ints.
    DATA lv_value TYPE i.

    IF gv_initialized = abap_true.
      RETURN.
    ENDIF.

    lv_value = 1.
    DO 31 TIMES.
      APPEND lv_value TO gt_pow2.
      IF sy-index < 31.
        lv_value = lv_value * 2.
      ENDIF.
    ENDDO.

    gt_len_base = VALUE #( ( 3 ) ( 4 ) ( 5 ) ( 6 ) ( 7 ) ( 8 ) ( 9 ) ( 10 ) ( 11 ) ( 13 )
      ( 15 ) ( 17 ) ( 19 ) ( 23 ) ( 27 ) ( 31 ) ( 35 ) ( 43 ) ( 51 ) ( 59 )
      ( 67 ) ( 83 ) ( 99 ) ( 115 ) ( 131 ) ( 163 ) ( 195 ) ( 227 ) ( 258 ) ).
    gt_len_extra = VALUE #( ( 0 ) ( 0 ) ( 0 ) ( 0 ) ( 0 ) ( 0 ) ( 0 ) ( 0 ) ( 1 ) ( 1 )
      ( 1 ) ( 1 ) ( 2 ) ( 2 ) ( 2 ) ( 2 ) ( 3 ) ( 3 ) ( 3 ) ( 3 )
      ( 4 ) ( 4 ) ( 4 ) ( 4 ) ( 5 ) ( 5 ) ( 5 ) ( 5 ) ( 0 ) ).
    gt_dist_base = VALUE #( ( 1 ) ( 2 ) ( 3 ) ( 4 ) ( 5 ) ( 7 ) ( 9 ) ( 13 ) ( 17 ) ( 25 )
      ( 33 ) ( 49 ) ( 65 ) ( 97 ) ( 129 ) ( 193 ) ( 257 ) ( 385 ) ( 513 ) ( 769 )
      ( 1025 ) ( 1537 ) ( 2049 ) ( 3073 ) ( 4097 ) ( 6145 ) ( 8193 ) ( 12289 ) ( 16385 ) ( 24577 ) ).
    gt_dist_extra = VALUE #( ( 0 ) ( 0 ) ( 0 ) ( 0 ) ( 1 ) ( 1 ) ( 2 ) ( 2 ) ( 3 ) ( 3 )
      ( 4 ) ( 4 ) ( 5 ) ( 5 ) ( 6 ) ( 6 ) ( 7 ) ( 7 ) ( 8 ) ( 8 )
      ( 9 ) ( 9 ) ( 10 ) ( 10 ) ( 11 ) ( 11 ) ( 12 ) ( 12 ) ( 13 ) ( 13 ) ).
    gt_order = VALUE #( ( 16 ) ( 17 ) ( 18 ) ( 0 ) ( 8 ) ( 7 ) ( 9 ) ( 6 ) ( 10 ) ( 5 )
      ( 11 ) ( 4 ) ( 12 ) ( 3 ) ( 13 ) ( 2 ) ( 14 ) ( 1 ) ( 15 ) ).

    " fixed Huffman codes (RFC 1951, 3.2.6)
    DO 288 TIMES.
      IF sy-index <= 144.
        APPEND 8 TO lt_lengths.
      ELSEIF sy-index <= 256.
        APPEND 9 TO lt_lengths.
      ELSEIF sy-index <= 280.
        APPEND 7 TO lt_lengths.
      ELSE.
        APPEND 8 TO lt_lengths.
      ENDIF.
    ENDDO.
    gs_fixed_lit = construct( it_lengths = lt_lengths iv_from = 1 iv_count = 288 ).

    CLEAR lt_lengths.
    DO 30 TIMES.
      APPEND 5 TO lt_lengths.
    ENDDO.
    gs_fixed_dist = construct( it_lengths = lt_lengths iv_from = 1 iv_count = 30 ).

    gv_initialized = abap_true.
  ENDMETHOD.


  METHOD construct.
    " canonical Huffman table: number of codes per length and symbols sorted by code
    DATA lt_offs TYPE ty_ints.
    DATA lv_len TYPE i.
    DATA lv_symbol TYPE i.
    DATA lv_offset TYPE i.

    DO 16 TIMES.
      APPEND 0 TO rs_huffman-counts.
      APPEND 0 TO lt_offs.
    ENDDO.
    DO iv_count TIMES.
      APPEND 0 TO rs_huffman-symbols.
    ENDDO.

    DO iv_count TIMES.
      READ TABLE it_lengths INDEX iv_from + sy-index - 1 INTO lv_len.
      rs_huffman-counts[ lv_len + 1 ] = rs_huffman-counts[ lv_len + 1 ] + 1.
    ENDDO.

    " offsets of the first symbol of each length (index = length + 1)
    lv_len = 1.
    WHILE lv_len < 15.
      lt_offs[ lv_len + 2 ] = lt_offs[ lv_len + 1 ] + rs_huffman-counts[ lv_len + 1 ].
      lv_len = lv_len + 1.
    ENDWHILE.

    DO iv_count TIMES.
      lv_symbol = sy-index - 1.
      READ TABLE it_lengths INDEX iv_from + lv_symbol INTO lv_len.
      IF lv_len <> 0.
        lv_offset = lt_offs[ lv_len + 1 ].
        rs_huffman-symbols[ lv_offset + 1 ] = lv_symbol.
        lt_offs[ lv_len + 1 ] = lv_offset + 1.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD constructor.
    DATA lv_byte TYPE x LENGTH 1.
    DATA lv_int TYPE i.
    DATA lv_pos TYPE i.

    mv_in_len = xstrlen( iv_data ).
    mv_max_length = iv_max_length.
    lv_pos = 0.
    WHILE lv_pos < mv_in_len.
      lv_byte = iv_data+lv_pos(1).
      lv_int = lv_byte.
      APPEND lv_int TO mt_in.
      lv_pos = lv_pos + 1.
    ENDWHILE.

    mv_in_pos = iv_bit_offset DIV 8.
    IF iv_bit_offset MOD 8 > 0.
      bits( iv_bit_offset MOD 8 ).
    ENDIF.
  ENDMETHOD.


  METHOD run.
    DATA lv_last TYPE i.
    DATA lv_type TYPE i.

    DO.
      lv_last = bits( 1 ).
      lv_type = bits( 2 ).
      CASE lv_type.
        WHEN 0.
          stored( ).
        WHEN 1.
          codes( is_lit = gs_fixed_lit is_dist = gs_fixed_dist ).
        WHEN 2.
          dynamic( ).
        WHEN OTHERS.
          fail( `invalid deflate block type 3` ).
      ENDCASE.
      IF lv_last = 1.
        EXIT.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD bits.
    DATA lv_byte TYPE i.

    WHILE mv_bitcnt < iv_need.
      IF mv_in_pos >= mv_in_len.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-decompression
                               iv_text   = `Deflate stream ends unexpectedly` ).
      ENDIF.
      READ TABLE mt_in INDEX mv_in_pos + 1 INTO lv_byte.
      mv_bitbuf = mv_bitbuf + lv_byte * gt_pow2[ mv_bitcnt + 1 ].
      mv_in_pos = mv_in_pos + 1.
      mv_bitcnt = mv_bitcnt + 8.
    ENDWHILE.

    rv_value = mv_bitbuf MOD gt_pow2[ iv_need + 1 ].
    mv_bitbuf = mv_bitbuf DIV gt_pow2[ iv_need + 1 ].
    mv_bitcnt = mv_bitcnt - iv_need.
  ENDMETHOD.


  METHOD decode.
    DATA lv_code TYPE i.
    DATA lv_first TYPE i.
    DATA lv_index TYPE i.
    DATA lv_count TYPE i.
    DATA lv_len TYPE i.

    lv_len = 1.
    WHILE lv_len <= 15.
      lv_code = lv_code + bits( 1 ).
      lv_count = is_huffman-counts[ lv_len + 1 ].
      IF lv_code - lv_count < lv_first.
        rv_symbol = is_huffman-symbols[ lv_index + lv_code - lv_first + 1 ].
        RETURN.
      ENDIF.
      lv_index = lv_index + lv_count.
      lv_first = ( lv_first + lv_count ) * 2.
      lv_code = lv_code * 2.
      lv_len = lv_len + 1.
    ENDWHILE.
    fail( `invalid Huffman code` ).
  ENDMETHOD.


  METHOD stored.
    DATA lv_len TYPE i.
    DATA lv_nlen TYPE i.
    DATA lv_byte TYPE i.

    " discard remaining bits of the current byte
    mv_bitbuf = 0.
    mv_bitcnt = 0.

    IF mv_in_pos + 4 > mv_in_len.
      fail( `stored block header incomplete` ).
    ENDIF.
    lv_len = mt_in[ mv_in_pos + 1 ] + mt_in[ mv_in_pos + 2 ] * 256.
    lv_nlen = mt_in[ mv_in_pos + 3 ] + mt_in[ mv_in_pos + 4 ] * 256.
    mv_in_pos = mv_in_pos + 4.
    IF lv_len + lv_nlen <> 65535.
      fail( `stored block length check failed` ).
    ENDIF.
    IF mv_in_pos + lv_len > mv_in_len.
      fail( `stored block incomplete` ).
    ENDIF.
    DO lv_len TIMES.
      READ TABLE mt_in INDEX mv_in_pos + sy-index INTO lv_byte.
      APPEND lv_byte TO mt_out.
    ENDDO.
    mv_in_pos = mv_in_pos + lv_len.
    check_length( ).
  ENDMETHOD.


  METHOD codes.
    DATA lv_symbol TYPE i.
    DATA lv_len TYPE i.
    DATA lv_dist TYPE i.
    DATA lv_from TYPE i.
    DATA lv_byte TYPE i.

    DO.
      lv_symbol = decode( is_lit ).
      IF lv_symbol < 256.
        APPEND lv_symbol TO mt_out.
      ELSEIF lv_symbol = 256.
        EXIT.
      ELSE.
        lv_symbol = lv_symbol - 257.
        IF lv_symbol >= 29.
          fail( `invalid length symbol` ).
        ENDIF.
        lv_len = gt_len_base[ lv_symbol + 1 ] + bits( gt_len_extra[ lv_symbol + 1 ] ).

        lv_symbol = decode( is_dist ).
        IF lv_symbol >= 30.
          fail( `invalid distance symbol` ).
        ENDIF.
        lv_dist = gt_dist_base[ lv_symbol + 1 ] + bits( gt_dist_extra[ lv_symbol + 1 ] ).
        IF lv_dist > lines( mt_out ).
          fail( `distance too far back` ).
        ENDIF.

        " copy byte by byte: source and target may overlap
        DO lv_len TIMES.
          lv_from = lines( mt_out ) - lv_dist + 1.
          READ TABLE mt_out INDEX lv_from INTO lv_byte.
          APPEND lv_byte TO mt_out.
        ENDDO.
      ENDIF.
      IF mv_max_length > 0 AND lines( mt_out ) > mv_max_length.
        check_length( ).
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD dynamic.
    DATA lt_lengths TYPE ty_ints.
    DATA lv_nlen TYPE i.
    DATA lv_ndist TYPE i.
    DATA lv_ncode TYPE i.
    DATA lv_index TYPE i.
    DATA lv_symbol TYPE i.
    DATA lv_len TYPE i.
    DATA lv_repeat TYPE i.
    DATA ls_lencode TYPE ty_huffman.
    DATA ls_lit TYPE ty_huffman.
    DATA ls_dist TYPE ty_huffman.

    lv_nlen = bits( 5 ) + 257.
    lv_ndist = bits( 5 ) + 1.
    lv_ncode = bits( 4 ) + 4.
    IF lv_nlen > 286 OR lv_ndist > 30.
      fail( `invalid code counts` ).
    ENDIF.

    DO 320 TIMES.
      APPEND 0 TO lt_lengths.
    ENDDO.

    " code length code lengths in the fixed order
    lv_index = 0.
    WHILE lv_index < lv_ncode.
      lt_lengths[ gt_order[ lv_index + 1 ] + 1 ] = bits( 3 ).
      lv_index = lv_index + 1.
    ENDWHILE.
    ls_lencode = construct( it_lengths = lt_lengths iv_from = 1 iv_count = 19 ).

    " literal/length and distance code lengths
    CLEAR lt_lengths.
    DO 320 TIMES.
      APPEND 0 TO lt_lengths.
    ENDDO.
    lv_index = 0.
    WHILE lv_index < lv_nlen + lv_ndist.
      lv_symbol = decode( ls_lencode ).
      IF lv_symbol < 16.
        lt_lengths[ lv_index + 1 ] = lv_symbol.
        lv_index = lv_index + 1.
      ELSE.
        lv_len = 0.
        IF lv_symbol = 16.
          IF lv_index = 0.
            fail( `repeat without previous length` ).
          ENDIF.
          lv_len = lt_lengths[ lv_index ].
          lv_repeat = 3 + bits( 2 ).
        ELSEIF lv_symbol = 17.
          lv_repeat = 3 + bits( 3 ).
        ELSE.
          lv_repeat = 11 + bits( 7 ).
        ENDIF.
        IF lv_index + lv_repeat > lv_nlen + lv_ndist.
          fail( `too many code lengths` ).
        ENDIF.
        DO lv_repeat TIMES.
          lt_lengths[ lv_index + 1 ] = lv_len.
          lv_index = lv_index + 1.
        ENDDO.
      ENDIF.
    ENDWHILE.

    IF lt_lengths[ 257 ] = 0.
      fail( `missing end-of-block code` ).
    ENDIF.

    ls_lit = construct( it_lengths = lt_lengths iv_from = 1 iv_count = lv_nlen ).
    ls_dist = construct( it_lengths = lt_lengths iv_from = lv_nlen + 1 iv_count = lv_ndist ).
    codes( is_lit = ls_lit is_dist = ls_dist ).
  ENDMETHOD.


  METHOD check_length.
    IF mv_max_length > 0 AND lines( mt_out ) > mv_max_length.
      fail( |output longer than expected { mv_max_length } bytes| ).
    ENDIF.
  ENDMETHOD.


  METHOD result.
    DATA lr_buffer TYPE REF TO data.
    DATA lv_len TYPE i.
    DATA lv_pos TYPE i.
    DATA lv_byte TYPE x LENGTH 1.
    DATA lv_chunk TYPE xstring.
    FIELD-SYMBOLS <lv_buffer> TYPE x.
    FIELD-SYMBOLS <lv_int> TYPE i.

    lv_len = lines( mt_out ).
    IF lv_len = 0.
      RETURN.
    ENDIF.

    " fill a fixed-length buffer in chunks to avoid repeated concatenation
    CREATE DATA lr_buffer TYPE x LENGTH 4096.
    ASSIGN lr_buffer->* TO <lv_buffer>.
    lv_pos = 0.
    LOOP AT mt_out ASSIGNING <lv_int>.
      lv_byte = <lv_int>.
      <lv_buffer>+lv_pos(1) = lv_byte.
      lv_pos = lv_pos + 1.
      IF lv_pos = 4096.
        lv_chunk = <lv_buffer>.
        CONCATENATE rv_result lv_chunk INTO rv_result IN BYTE MODE.
        lv_pos = 0.
      ENDIF.
    ENDLOOP.
    IF lv_pos > 0.
      lv_chunk = <lv_buffer>(lv_pos).
      CONCATENATE rv_result lv_chunk INTO rv_result IN BYTE MODE.
    ENDIF.
  ENDMETHOD.


  METHOD fail.
    zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-decompression
                           iv_text   = |Inflate: { iv_text }| ).
  ENDMETHOD.
ENDCLASS.

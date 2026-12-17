CLASS ltcl_stream DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS int4_big_endian FOR TESTING.
    METHODS int4_little_endian FOR TESTING.
    METHODS all_blocks FOR TESTING RAISING zcx_trqv_error.
    METHODS lzc_not_supported FOR TESTING.
    METHODS truncated_file FOR TESTING.
    METHODS missing_magic FOR TESTING.
    METHODS header_record_skipped FOR TESTING RAISING zcx_trqv_error.
    METHODS stream
      IMPORTING
        !iv_file         TYPE xstring
      RETURNING
        VALUE(ro_stream) TYPE REF TO zcl_trqv_data_stream
      RAISING
        zcx_trqv_error.
ENDCLASS.


CLASS ltcl_stream IMPLEMENTATION.

  METHOD stream.
    DATA lo_decompressor TYPE REF TO zcl_trqv_lzh_decompressor.

    CREATE OBJECT lo_decompressor EXPORTING iv_mode = zcl_trqv_lzh_decompressor=>c_mode-own_only.
    CREATE OBJECT ro_stream
      EXPORTING
        iv_file         = iv_file
        io_decompressor = lo_decompressor.
  ENDMETHOD.

  METHOD int4_big_endian.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_data_stream=>read_int4_be( iv_data = CONV xstring( 'FFFFFFFE' ) iv_offset = 0 )
      exp = -2 ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_data_stream=>read_int4_be( iv_data = CONV xstring( '0000000102' ) iv_offset = 1 )
      exp = 258 ).
  ENDMETHOD.

  METHOD int4_little_endian.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_data_stream=>read_int4_le( iv_data = CONV xstring( '00400000' ) iv_offset = 0 )
      exp = 16384 ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_data_stream=>read_int4_le( iv_data = CONV xstring( 'FEFFFFFF' ) iv_offset = 0 )
      exp = -2 ).
  ENDMETHOD.

  METHOD all_blocks.
    DATA lo_stream TYPE REF TO zcl_trqv_data_stream.
    DATA lv_block TYPE xstring.
    DATA lv_count TYPE i.

    lo_stream = stream( zcl_trqv_test_data=>get( `FILE` ) ).
    DO.
      lv_block = lo_stream->next_block( ).
      IF lv_block IS INITIAL.
        EXIT.
      ENDIF.
      lv_count = lv_count + 1.
    ENDDO.
    cl_abap_unit_assert=>assert_equals( act = lv_count exp = zcl_trqv_test_data=>c_blocks ).
    cl_abap_unit_assert=>assert_equals( act = lo_stream->mv_blocks exp = zcl_trqv_test_data=>c_blocks ).
    cl_abap_unit_assert=>assert_equals( act = lo_stream->mv_bytes_unpacked exp = zcl_trqv_test_data=>c_stream_bytes ).
  ENDMETHOD.

  METHOD lzc_not_supported.
    DATA lv_file TYPE xstring.
    " header (8 bytes) + block with version 0x11 (LZC)
    lv_file = '000000085453542000000014000000000000400011' && '1F9D00' && '0102030405'.
    TRY.
        stream( lv_file )->next_block( ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_equals( act = lx_error->mv_reason exp = zcx_trqv_error=>c_reason-lzc_unsupported ).
    ENDTRY.
  ENDMETHOD.

  METHOD truncated_file.
    DATA lv_file TYPE xstring.

    lv_file = zcl_trqv_test_data=>get( `FILE` ).
    lv_file = lv_file(100).
    TRY.
        stream( lv_file )->next_block( ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_equals( act = lx_error->mv_reason exp = zcx_trqv_error=>c_reason-truncated ).
    ENDTRY.
  ENDMETHOD.

  METHOD missing_magic.
    DATA lv_file TYPE xstring.

    lv_file = '00000008545354200000001400000000000040001200000000000000'.
    TRY.
        stream( lv_file )->next_block( ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_equals( act = lx_error->mv_reason exp = zcx_trqv_error=>c_reason-unknown_format ).
    ENDTRY.
  ENDMETHOD.

  METHOD header_record_skipped.
    DATA lv_file TYPE xstring.
    DATA lv_rest TYPE xstring.
    DATA lv_data TYPE xstring.
    DATA lv_header TYPE xstring.

    " file header (16 bytes), then another header record of 20 bytes with a space at offset 4
    lv_data = zcl_trqv_test_data=>get( `FILE` ).
    lv_rest = lv_data+16.
    lv_file = lv_data(16).
    lv_header = '0000001420484541444552205245434F52442020'.
    CONCATENATE lv_file lv_header lv_rest INTO lv_file IN BYTE MODE.
    cl_abap_unit_assert=>assert_not_initial( stream( lv_file )->next_block( ) ).
  ENDMETHOD.

ENDCLASS.

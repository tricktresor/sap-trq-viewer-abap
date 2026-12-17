CLASS ltcl_lzh DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS shift_bits FOR TESTING.
    METHODS shift_zero FOR TESTING.
    METHODS own_inflate FOR TESTING RAISING zcx_trqv_error.
    METHODS auto_mode FOR TESTING RAISING zcx_trqv_error.
    METHODS wrong_length FOR TESTING.
ENDCLASS.


CLASS ltcl_lzh IMPLEMENTATION.

  METHOD shift_bits.
    " byte i = (byte[i] >> s) | (byte[i+1] << (8 - s))
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_lzh_decompressor=>shift_bits( iv_data = CONV xstring( '8001' ) iv_bits = 1 )
      exp = CONV xstring( 'C000' ) ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_lzh_decompressor=>shift_bits( iv_data = CONV xstring( 'F00F' ) iv_bits = 4 )
      exp = CONV xstring( 'FF00' ) ).
  ENDMETHOD.

  METHOD shift_zero.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_lzh_decompressor=>shift_bits( iv_data = CONV xstring( 'ABCD' ) iv_bits = 0 )
      exp = CONV xstring( 'ABCD' ) ).
  ENDMETHOD.

  METHOD own_inflate.
    DATA lo_cut TYPE REF TO zcl_trqv_lzh_decompressor.
    DATA lv_plain TYPE xstring.

    lv_plain = zcl_trqv_test_data=>get( `PLAIN` ).
    CREATE OBJECT lo_cut EXPORTING iv_mode = zcl_trqv_lzh_decompressor=>c_mode-own_only.
    cl_abap_unit_assert=>assert_equals(
      act = lo_cut->decompress( iv_data            = zcl_trqv_test_data=>get( `LZHFIXED` )
                                iv_expected_length = xstrlen( lv_plain ) )
      exp = lv_plain ).
    cl_abap_unit_assert=>assert_equals( act = lo_cut->mv_used_own exp = 1 ).
  ENDMETHOD.

  METHOD auto_mode.
    " CL_ABAP_GZIP or own inflate: the result must be the same
    DATA lo_cut TYPE REF TO zcl_trqv_lzh_decompressor.
    DATA lv_plain TYPE xstring.

    lv_plain = zcl_trqv_test_data=>get( `PLAIN` ).
    CREATE OBJECT lo_cut.
    cl_abap_unit_assert=>assert_equals(
      act = lo_cut->decompress( iv_data            = zcl_trqv_test_data=>get( `LZHFIXED` )
                                iv_expected_length = xstrlen( lv_plain ) )
      exp = lv_plain ).
    cl_abap_unit_assert=>assert_equals( act = lo_cut->mv_used_gzip + lo_cut->mv_used_own exp = 1 ).
  ENDMETHOD.

  METHOD wrong_length.
    DATA lo_cut TYPE REF TO zcl_trqv_lzh_decompressor.

    CREATE OBJECT lo_cut EXPORTING iv_mode = zcl_trqv_lzh_decompressor=>c_mode-own_only.
    TRY.
        lo_cut->decompress( iv_data = zcl_trqv_test_data=>get( `LZHFIXED` ) iv_expected_length = 5 ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error ##NO_HANDLER.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

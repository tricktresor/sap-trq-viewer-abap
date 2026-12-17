CLASS ltcl_inflate DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS fixed_huffman FOR TESTING RAISING zcx_trqv_error.
    METHODS dynamic_huffman FOR TESTING RAISING zcx_trqv_error.
    METHODS stored_block FOR TESTING RAISING zcx_trqv_error.
    METHODS bit_offset FOR TESTING RAISING zcx_trqv_error.
    METHODS byte_offset FOR TESTING RAISING zcx_trqv_error.
    METHODS invalid_block_type FOR TESTING.
    METHODS truncated_stream FOR TESTING.
    METHODS max_length FOR TESTING.
ENDCLASS.


CLASS ltcl_inflate IMPLEMENTATION.

  METHOD fixed_huffman.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_inflate=>inflate( zcl_trqv_test_data=>get( `FIXED` ) )
      exp = zcl_trqv_test_data=>get( `PLAIN` ) ).
  ENDMETHOD.

  METHOD dynamic_huffman.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_inflate=>inflate( zcl_trqv_test_data=>get( `DYNAMIC` ) )
      exp = zcl_trqv_test_data=>get( `DYNPLAIN` ) ).
  ENDMETHOD.

  METHOD stored_block.
    DATA lv_expected TYPE xstring.

    lv_expected = cl_abap_codepage=>convert_to( source = `stored block!` codepage = `UTF-8` ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_inflate=>inflate( zcl_trqv_test_data=>get( `STORED` ) )
      exp = lv_expected ).
  ENDMETHOD.

  METHOD bit_offset.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_inflate=>inflate( iv_data = zcl_trqv_test_data=>get( `FIXED3` ) iv_bit_offset = 3 )
      exp = zcl_trqv_test_data=>get( `PLAIN` ) ).
  ENDMETHOD.

  METHOD byte_offset.
    DATA lv_data TYPE xstring.
    DATA lv_prefix TYPE xstring VALUE 'ABCD'.
    DATA lv_fixed TYPE xstring.

    lv_fixed = zcl_trqv_test_data=>get( `FIXED` ).
    CONCATENATE lv_prefix lv_fixed INTO lv_data IN BYTE MODE.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_inflate=>inflate( iv_data = lv_data iv_bit_offset = 16 )
      exp = zcl_trqv_test_data=>get( `PLAIN` ) ).
  ENDMETHOD.

  METHOD invalid_block_type.
    " first bits: last = 1, type = 3 (invalid)
    TRY.
        zcl_trqv_inflate=>inflate( CONV xstring( '07' ) ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_equals( act = lx_error->mv_reason exp = zcx_trqv_error=>c_reason-decompression ).
    ENDTRY.
  ENDMETHOD.

  METHOD truncated_stream.
    DATA lv_data TYPE xstring.

    lv_data = zcl_trqv_test_data=>get( `DYNAMIC` ).
    lv_data = lv_data(20).
    TRY.
        zcl_trqv_inflate=>inflate( lv_data ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error ##NO_HANDLER.
    ENDTRY.
  ENDMETHOD.

  METHOD max_length.
    TRY.
        zcl_trqv_inflate=>inflate( iv_data = zcl_trqv_test_data=>get( `FIXED` ) iv_max_length = 10 ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error ##NO_HANDLER.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

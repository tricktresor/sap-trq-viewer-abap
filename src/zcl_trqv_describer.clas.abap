"! <p class="shorttext synchronized">TRQ viewer: descriptions and preparation</p>
"! Prepares a parsed transport request for display: object descriptions,
"! type dependent attributes, texts for codes, tables, sources (incl.
"! complete class source), comparison table per object type, header data.
CLASS zcl_trqv_describer DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS c_max_cell TYPE i VALUE 60.
    CONSTANTS c_corr TYPE string VALUE `CORR`.

    TYPES:
      BEGIN OF ty_profile,
        object  TYPE string,
        tabname TYPE string,
        fields  TYPE string_table,
      END OF ty_profile,
      ty_profiles TYPE STANDARD TABLE OF ty_profile WITH DEFAULT KEY.

    "! Include of an ABAPREADREPOS section
    TYPES:
      BEGIN OF ty_include,
        name   TYPE string,
        clsname TYPE string,
        method TYPE string,
        header TYPE string,
        lines  TYPE string_table,
      END OF ty_include,
      ty_includes TYPE STANDARD TABLE OF ty_include WITH DEFAULT KEY.

    "! Group of objects of one type (tree node)
    TYPES:
      BEGIN OF ty_type_group,
        key     TYPE string,
        text    TYPE string,
        indexes TYPE STANDARD TABLE OF i WITH DEFAULT KEY,
      END OF ty_type_group,
      ty_type_groups TYPE STANDARD TABLE OF ty_type_group WITH DEFAULT KEY.

    "! @parameter iv_system_texts | read object type texts with TR_OBJECT_TABLE (off in unit tests)
    METHODS constructor
      IMPORTING
        !is_request      TYPE zif_trqv_types=>ty_request
        !iv_language     TYPE sy-langu DEFAULT 'D'
        !iv_system_texts TYPE abap_bool DEFAULT abap_true.

    METHODS set_language
      IMPORTING
        !iv_language TYPE sy-langu.

    METHODS get_request
      RETURNING
        VALUE(rs_request) TYPE zif_trqv_types=>ty_request.

    "! Object description from the first matching text table (spec 5.2)
    METHODS description
      IMPORTING
        !is_object     TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rv_text) TYPE string.

    "! Text of an object type (KO100), fallback the type itself
    METHODS object_type_text
      IMPORTING
        !iv_pgmid      TYPE string
        !iv_object     TYPE string
      RETURNING
        VALUE(rv_text) TYPE string.

    "! Objects grouped by type: sorted by type text, CORR last
    METHODS type_groups
      IMPORTING
        !iv_filter       TYPE string OPTIONAL
      RETURNING
        VALUE(rt_groups) TYPE ty_type_groups.

    METHODS matches_filter
      IMPORTING
        !is_object       TYPE zif_trqv_types=>ty_object
        !iv_filter       TYPE string
      RETURNING
        VALUE(rv_result) TYPE abap_bool.

    METHODS is_deletion
      IMPORTING
        !is_object       TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rv_result) TYPE abap_bool.

    "! Text for a code value (spec 5.4), initial if unknown
    METHODS code_text
      IMPORTING
        !iv_tabname    TYPE string
        !iv_field      TYPE string
        !iv_value      TYPE string
      RETURNING
        VALUE(rv_text) TYPE string.

    "! Display value: initial check, leading zeros, code text, cut to 60
    METHODS format_value
      IMPORTING
        !iv_tabname     TYPE string
        !iv_field       TYPE string
        !iv_value       TYPE string
        !iv_cut         TYPE abap_bool DEFAULT abap_true
      RETURNING
        VALUE(rv_value) TYPE string.

    "! Detail text of an object (spec 5.3)
    METHODS object_details
      IMPORTING
        !is_object      TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! Short text of the request (E07T)
    METHODS request_description
      RETURNING
        VALUE(rv_text) TYPE string.

    "! Header data of the request (spec 5.7)
    METHODS request_details
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! Sections of one table and mode merged, empty delete sections dropped
    METHODS merged_sections
      IMPORTING
        !it_sections       TYPE zif_trqv_types=>ty_sections
        !iv_with_sources   TYPE abap_bool DEFAULT abap_false
      RETURNING
        VALUE(rt_sections) TYPE zif_trqv_types=>ty_sections.

    "! Table prepared for display (spec 5.5)
    METHODS section_grid
      IMPORTING
        !is_section    TYPE zif_trqv_types=>ty_section
        !iv_obj_name   TYPE string OPTIONAL
      RETURNING
        VALUE(rs_grid) TYPE zif_trqv_types=>ty_grid.

    "! Comparison table of all objects of one type (spec 5.6)
    METHODS type_grid
      IMPORTING
        !is_group      TYPE ty_type_group
      RETURNING
        VALUE(rs_grid) TYPE zif_trqv_types=>ty_grid.

    "! Grid as aligned text lines
    METHODS grid_to_text
      IMPORTING
        !is_grid        TYPE zif_trqv_types=>ty_grid
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! Fields of a table (DD03L) as grid
    METHODS fields_grid
      IMPORTING
        !is_object     TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rs_grid) TYPE zif_trqv_types=>ty_grid.

    "! Keys from E071K for TABU/TDAT/VDAT/CDAT
    METHODS keys_grid
      IMPORTING
        !is_object     TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rs_grid) TYPE zif_trqv_types=>ty_grid.

    "! Includes (ABAPREADREPOS) of an object
    METHODS includes
      IMPORTING
        !is_object         TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rt_includes) TYPE ty_includes.

    "! Source units of an object incl. abapGit file names
    METHODS sources
      IMPORTING
        !is_object        TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rt_sources) TYPE zif_trqv_types=>ty_sources.

    "! Program attributes from the TRDIR header of an include (spec 3.11)
    METHODS trdir_attributes
      IMPORTING
        !iv_header       TYPE string
      RETURNING
        VALUE(rt_values) TYPE zif_trqv_types=>ty_values.

    "! Profile values of an object (spec 5.3 point 4), names TAB-FIELD
    METHODS profile_values
      IMPORTING
        !is_object       TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rt_values) TYPE zif_trqv_types=>ty_values.

    METHODS get_profiles
      RETURNING
        VALUE(rt_profiles) TYPE ty_profiles.

    "! abapGit file name part: lower case, / replaced by #
    CLASS-METHODS abapgit_name
      IMPORTING
        !iv_name       TYPE string
      RETURNING
        VALUE(rv_name) TYPE string.

  PROTECTED SECTION.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_code,
        tabname TYPE string,
        field   TYPE string,
        value   TYPE string,
        text    TYPE string,
      END OF ty_code,
      ty_codes TYPE HASHED TABLE OF ty_code WITH UNIQUE KEY tabname field value.
    TYPES:
      BEGIN OF ty_type_text,
        pgmid  TYPE string,
        object TYPE string,
        text   TYPE string,
      END OF ty_type_text,
      ty_type_texts TYPE HASHED TABLE OF ty_type_text WITH UNIQUE KEY pgmid object.
    TYPES:
      BEGIN OF ty_description,
        pos  TYPE i,
        text TYPE string,
      END OF ty_description,
      ty_descriptions TYPE HASHED TABLE OF ty_description WITH UNIQUE KEY pos.

    DATA ms_request TYPE zif_trqv_types=>ty_request.
    DATA mv_language TYPE sy-langu.
    DATA mv_system_texts TYPE abap_bool.
    DATA mt_codes TYPE ty_codes.
    DATA mt_profiles TYPE ty_profiles.
    DATA mt_type_texts TYPE ty_type_texts.
    DATA mt_ko100 TYPE STANDARD TABLE OF ko100 WITH DEFAULT KEY.
    DATA mv_ko100_loaded TYPE abap_bool.
    DATA mt_descriptions TYPE ty_descriptions.
    DATA mt_text_tables TYPE string_table.
    DATA mt_text_fields TYPE string_table.

    METHODS init_codes.
    METHODS add_code
      IMPORTING
        !iv_tabname TYPE string
        !iv_field   TYPE string
        !iv_value   TYPE string
        !iv_text    TYPE string.
    METHODS init_profiles.
    METHODS add_profile
      IMPORTING
        !iv_object  TYPE string
        !iv_tabname TYPE string
        !iv_fields  TYPE string.
    METHODS field_type
      IMPORTING
        !iv_tabname    TYPE string
        !iv_field      TYPE string
      RETURNING
        VALUE(rv_type) TYPE string.
    METHODS language_field
      IMPORTING
        !iv_tabname     TYPE string
      RETURNING
        VALUE(rv_field) TYPE string.
    METHODS rows_of
      IMPORTING
        !it_sections   TYPE zif_trqv_types=>ty_sections
        !iv_tabname    TYPE string
      RETURNING
        VALUE(rt_rows) TYPE zif_trqv_types=>ty_rows.
    METHODS text_of_row
      IMPORTING
        !is_row        TYPE zif_trqv_types=>ty_row
      RETURNING
        VALUE(rv_text) TYPE string.
    METHODS text_in_language
      IMPORTING
        !it_rows       TYPE zif_trqv_types=>ty_rows
        !iv_tabname    TYPE string
      RETURNING
        VALUE(rv_text) TYPE string.
    METHODS compute_description
      IMPORTING
        !is_object     TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rv_text) TYPE string.
    METHODS profile_lines
      IMPORTING
        !is_object      TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rt_lines) TYPE string_table.
    METHODS type_specific_lines
      IMPORTING
        !is_object      TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rt_lines) TYPE string_table.
    METHODS class_sources
      IMPORTING
        !is_object        TYPE zif_trqv_types=>ty_object
        !it_includes      TYPE ty_includes
      RETURNING
        VALUE(rt_sources) TYPE zif_trqv_types=>ty_sources.
    METHODS function_sources
      IMPORTING
        !is_object        TYPE zif_trqv_types=>ty_object
        !it_includes      TYPE ty_includes
      RETURNING
        VALUE(rt_sources) TYPE zif_trqv_types=>ty_sources.
    METHODS cds_source
      IMPORTING
        !is_object      TYPE zif_trqv_types=>ty_object
      RETURNING
        VALUE(rt_lines) TYPE string_table.
    METHODS finalize_grid
      IMPORTING
        !iv_drop_first_key TYPE abap_bool DEFAULT abap_false
        !iv_obj_name       TYPE string OPTIONAL
        !iv_first_key      TYPE i DEFAULT 0
      CHANGING
        !cs_grid           TYPE zif_trqv_types=>ty_grid.
    METHODS add_line
      IMPORTING
        !iv_label TYPE string
        !iv_value TYPE string
      CHANGING
        !ct_lines TYPE string_table.
    CLASS-METHODS has_real_code
      IMPORTING
        !it_lines        TYPE string_table
      RETURNING
        VALUE(rv_result) TYPE abap_bool.
    CLASS-METHODS to_int
      IMPORTING
        !iv_text        TYPE string
      RETURNING
        VALUE(rv_value) TYPE i.
    CLASS-METHODS pad_right
      IMPORTING
        !iv_text       TYPE string
        !iv_length     TYPE i
      RETURNING
        VALUE(rv_text) TYPE string.
ENDCLASS.



CLASS zcl_trqv_describer IMPLEMENTATION.


  METHOD constructor.
    ms_request = is_request.
    mv_language = iv_language.
    mv_system_texts = iv_system_texts.

    mt_text_tables = VALUE #( ( `SEOCLASSTX` ) ( `DD04T` ) ( `DD01T` ) ( `DD02T` ) ( `DD25T` )
      ( `DD40T` ) ( `DD30T` ) ( `TRDIRT` ) ( `TLIBT` ) ( `TSTCT` ) ( `TDEVCT` ) ( `DDDDLSRCT` )
      ( `SXC_ATTRT` ) ( `TOBJT` ) ( `TOBCT` ) ( `VCLDIRT` ) ( `CUS_IMGACT` ) ( `CUS_ACTT` )
      ( `OBJT` ) ( `TRNSPACETT` ) ( `TTREET` ) ( `ENHTEXT` ) ( `TOJTT` ) ( `DOKTL` ) ).
    mt_text_fields = VALUE #( ( `DDTEXT` ) ( `DESCRIPT` ) ( `TEXT` ) ( `TTEXT` ) ( `AREAT` )
      ( `CTEXT` ) ( `STEXT` ) ( `DESCRIPTN` ) ( `SHORTTEXT` ) ( `AS4TEXT` ) ).

    init_codes( ).
    init_profiles( ).
  ENDMETHOD.


  METHOD set_language.
    mv_language = iv_language.
    CLEAR: mt_descriptions, mt_type_texts.
  ENDMETHOD.


  METHOD get_request.
    rs_request = ms_request.
  ENDMETHOD.


  METHOD get_profiles.
    rt_profiles = mt_profiles.
  ENDMETHOD.


  METHOD init_codes.
    add_code( iv_tabname = `DD02L` iv_field = `TABCLASS` iv_value = `TRANSP` iv_text = `transparent table` ).
    add_code( iv_tabname = `DD02L` iv_field = `TABCLASS` iv_value = `INTTAB` iv_text = `structure` ).
    add_code( iv_tabname = `DD02L` iv_field = `TABCLASS` iv_value = `APPEND` iv_text = `append structure` ).
    add_code( iv_tabname = `DD02L` iv_field = `TABCLASS` iv_value = `VIEW` iv_text = `view` ).
    add_code( iv_tabname = `DD02L` iv_field = `TABCLASS` iv_value = `POOL` iv_text = `pooled table` ).
    add_code( iv_tabname = `DD02L` iv_field = `TABCLASS` iv_value = `CLUSTER` iv_text = `cluster table` ).

    add_code( iv_tabname = `DD02L` iv_field = `CONTFLAG` iv_value = `A` iv_text = `application table` ).
    add_code( iv_tabname = `DD02L` iv_field = `CONTFLAG` iv_value = `C` iv_text = `customizing` ).
    add_code( iv_tabname = `DD02L` iv_field = `CONTFLAG` iv_value = `L` iv_text = `temporary data` ).
    add_code( iv_tabname = `DD02L` iv_field = `CONTFLAG` iv_value = `G` iv_text = `customizing, protected` ).
    add_code( iv_tabname = `DD02L` iv_field = `CONTFLAG` iv_value = `E` iv_text = `control table` ).
    add_code( iv_tabname = `DD02L` iv_field = `CONTFLAG` iv_value = `S` iv_text = `system table` ).
    add_code( iv_tabname = `DD02L` iv_field = `CONTFLAG` iv_value = `W` iv_text = `system table (code)` ).

    add_code( iv_tabname = `DD02L` iv_field = `EXCLASS` iv_value = `1` iv_text = `not extensible` ).
    add_code( iv_tabname = `DD02L` iv_field = `EXCLASS` iv_value = `2` iv_text = `character-like` ).
    add_code( iv_tabname = `DD02L` iv_field = `EXCLASS` iv_value = `3` iv_text = `character-like or numeric` ).
    add_code( iv_tabname = `DD02L` iv_field = `EXCLASS` iv_value = `4` iv_text = `extensible in any way` ).

    add_code( iv_tabname = `DD09L` iv_field = `TABART` iv_value = `APPL0` iv_text = `master data` ).
    add_code( iv_tabname = `DD09L` iv_field = `TABART` iv_value = `APPL1` iv_text = `transaction data` ).
    add_code( iv_tabname = `DD09L` iv_field = `TABART` iv_value = `APPL2` iv_text = `organization/customizing` ).
    add_code( iv_tabname = `DD09L` iv_field = `BUFALLOW` iv_value = `N` iv_text = `not allowed` ).
    add_code( iv_tabname = `DD09L` iv_field = `BUFALLOW` iv_value = `A` iv_text = `allowed but switched off` ).
    add_code( iv_tabname = `DD09L` iv_field = `BUFALLOW` iv_value = `X` iv_text = `switched on` ).
    add_code( iv_tabname = `DD09L` iv_field = `PUFFERUNG` iv_value = `P` iv_text = `single records` ).
    add_code( iv_tabname = `DD09L` iv_field = `PUFFERUNG` iv_value = `G` iv_text = `generic` ).
    add_code( iv_tabname = `DD09L` iv_field = `PUFFERUNG` iv_value = `X` iv_text = `full` ).

    add_code( iv_tabname = `SEOCLASSDF` iv_field = `CATEGORY` iv_value = `00` iv_text = `general` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `CATEGORY` iv_value = `01` iv_text = `exit class` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `CATEGORY` iv_value = `05` iv_text = `test class` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `CATEGORY` iv_value = `10` iv_text = `persistent` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `CATEGORY` iv_value = `40` iv_text = `exception class` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `CATEGORY` iv_value = `45` iv_text = `area class` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `EXPOSURE` iv_value = `0` iv_text = `create private` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `EXPOSURE` iv_value = `1` iv_text = `create protected` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `EXPOSURE` iv_value = `2` iv_text = `create public` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `STATE` iv_value = `0` iv_text = `modeled only` ).
    add_code( iv_tabname = `SEOCLASSDF` iv_field = `STATE` iv_value = `1` iv_text = `implemented` ).

    add_code( iv_tabname = `E070` iv_field = `TRFUNCTION` iv_value = `K` iv_text = `workbench request` ).
    add_code( iv_tabname = `E070` iv_field = `TRFUNCTION` iv_value = `W` iv_text = `customizing request` ).
    add_code( iv_tabname = `E070` iv_field = `TRFUNCTION` iv_value = `T` iv_text = `transport of copies` ).
    add_code( iv_tabname = `E070` iv_field = `TRFUNCTION` iv_value = `S` iv_text = `development/correction` ).
    add_code( iv_tabname = `E070` iv_field = `TRFUNCTION` iv_value = `R` iv_text = `repair` ).
    add_code( iv_tabname = `E070` iv_field = `TRFUNCTION` iv_value = `Q` iv_text = `customizing task` ).
    add_code( iv_tabname = `E070` iv_field = `TRFUNCTION` iv_value = `X` iv_text = `unclassified task` ).
    add_code( iv_tabname = `E070` iv_field = `TRFUNCTION` iv_value = `C` iv_text = `relocation` ).
    add_code( iv_tabname = `E070` iv_field = `TRFUNCTION` iv_value = `D` iv_text = `patch` ).
    add_code( iv_tabname = `E070` iv_field = `TRSTATUS` iv_value = `D` iv_text = `modifiable` ).
    add_code( iv_tabname = `E070` iv_field = `TRSTATUS` iv_value = `L` iv_text = `modifiable, protected` ).
    add_code( iv_tabname = `E070` iv_field = `TRSTATUS` iv_value = `O` iv_text = `release started` ).
    add_code( iv_tabname = `E070` iv_field = `TRSTATUS` iv_value = `R` iv_text = `released` ).
    add_code( iv_tabname = `E070` iv_field = `TRSTATUS` iv_value = `N` iv_text = `released (with import protection)` ).

    add_code( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `1` iv_text = `executable program` ).
    add_code( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `I` iv_text = `include` ).
    add_code( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `M` iv_text = `module pool` ).
    add_code( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `F` iv_text = `function group` ).
    add_code( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `S` iv_text = `subroutine pool` ).
    add_code( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `J` iv_text = `interface pool` ).
    add_code( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `K` iv_text = `class pool` ).
    add_code( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `T` iv_text = `type group` ).
    add_code( iv_tabname = `TRDIR` iv_field = `SUBC` iv_value = `X` iv_text = `XSLT program` ).

    add_code( iv_tabname = `E071` iv_field = `OBJFUNC` iv_value = `D` iv_text = `deletion` ).
    add_code( iv_tabname = `E071` iv_field = `OBJFUNC` iv_value = `K` iv_text = `keys (E071K)` ).
    add_code( iv_tabname = `E071` iv_field = `OBJFUNC` iv_value = `M` iv_text = `delete and recreate` ).
  ENDMETHOD.


  METHOD add_code.
    DATA ls_code TYPE ty_code.

    ls_code-tabname = iv_tabname.
    ls_code-field = iv_field.
    ls_code-value = iv_value.
    ls_code-text = iv_text.
    INSERT ls_code INTO TABLE mt_codes.
  ENDMETHOD.


  METHOD init_profiles.
    DATA lv_seo TYPE string.

    lv_seo = `CATEGORY EXPOSURE STATE CLSFINAL CLSABSTRCT FIXPT UNICODE WITH_UNIT_TESTS DURATION_TYPE RISK_LEVEL `
          && `MSG_ID CLSSHAREDMEMORY CLSPROXY R3RELEASE AUTHOR CREATEDON CHANGEDBY CHANGEDON`.
    add_profile( iv_object = `CLAS` iv_tabname = `SEOCLASSDF` iv_fields = lv_seo ).
    add_profile( iv_object = `INTF` iv_tabname = `SEOCLASSDF` iv_fields = lv_seo ).
    add_profile( iv_object = `DTEL` iv_tabname = `DD04L` iv_fields =
      `DOMNAME REFKIND REFTYPE DATATYPE LENG DECIMALS OUTPUTLEN LOWERCASE SIGNFLAG CONVEXIT SHLPNAME SHLPFIELD `
      && `MEMORYID LOGFLAG HEADLEN SCRLEN1 SCRLEN2 SCRLEN3 AS4USER AS4DATE` ).
    add_profile( iv_object = `DOMA` iv_tabname = `DD01L` iv_fields =
      `DATATYPE LENG OUTPUTLEN DECIMALS LOWERCASE SIGNFLAG VALEXI ENTITYTAB CONVEXIT AS4USER AS4DATE` ).
    add_profile( iv_object = `TABL` iv_tabname = `DD02L` iv_fields =
      `TABCLASS CONTFLAG CLIDEP LANGDEP BUFFERED MAINFLAG EXCLASS AUTHCLASS SQLTAB MASTERLANG AS4USER AS4DATE` ).
    add_profile( iv_object = `TABL` iv_tabname = `DD09L` iv_fields =
      `TABART TABKAT BUFALLOW PUFFERUNG SCHFELDANZ PROTOKOLL TRANSPFLAG JAVAONLY ROWORCOLST` ).
    add_profile( iv_object = `TTYP` iv_tabname = `DD40L` iv_fields =
      `ROWTYPE ROWKIND DATATYPE LENG DECIMALS ACCESSMODE KEYDEF KEYKIND KEYFDCOUNT GENERIC TTYPKIND RANGE_CTYP AS4USER AS4DATE` ).
    add_profile( iv_object = `VIEW` iv_tabname = `DD25L` iv_fields =
      `VIEWCLASS ROOTTAB READONLY CUSTOMAUTH VIEWGRANT GLOBALFLAG AS4USER AS4DATE` ).
    add_profile( iv_object = `SHLP` iv_tabname = `DD30L` iv_fields =
      `ISSIMPLE SELMETHOD SELMTYPE TEXTTAB SELMEXIT DIALOGTYPE HOTKEY AUTOSUGGEST FUZZY_SEARCH AS4USER AS4DATE` ).
    add_profile( iv_object = `TRAN` iv_tabname = `TSTC` iv_fields = `PGMNA DYPNO MENUE CINFO ARBGB` ).
    add_profile( iv_object = `TRAN` iv_tabname = `TSTCP` iv_fields = `PARAM` ).
    add_profile( iv_object = `MSAG` iv_tabname = `T100A` iv_fields = `MASTERLANG APPLCLASS RESPUSER LASTUSER LDATE` ).
    add_profile( iv_object = `DEVC` iv_tabname = `TDEVC` iv_fields =
      `PARENTCL DLVUNIT COMPONENT APPLICAT PACKTYPE MAINPACK PERMINHER SRV_CHECK CLI_CHECK ENCAPSULATION `
      && `AS4USER CREATED_BY CREATED_ON CHANGED_BY CHANGED_ON` ).
    add_profile( iv_object = `DDLS` iv_tabname = `DDDDLSRC` iv_fields = `PARENTNAME AS4USER AS4DATE AS4TIME` ).
    add_profile( iv_object = `ENHO` iv_tabname = `ENHHEADER` iv_fields = `VERSION TYPE ENHTOOLTYPE STATE UPGRADE GENERATED` ).
    add_profile( iv_object = `ENHS` iv_tabname = `ENHSPOTHEADER` iv_fields =
      `VERSION TOOL_TYPE INTERNAL AUTHOR CREATEDON CHANGEDBY CHANGEDON` ).
    add_profile( iv_object = `SXCI` iv_tabname = `SXC_ATTR` iv_fields =
      `ACTIVE MST_LANG LAYER MIG_ENHNAME ANAME ADATE UNAME UDATE` ).
    add_profile( iv_object = `SXCI` iv_tabname = `SXC_EXIT` iv_fields = `EXIT_NAME` ).
    add_profile( iv_object = `VCLS` iv_tabname = `VCLDIR` iv_fields =
      `AUTHOR CHANGEDATE EXITPROG HIEROPSOFF READKIND BASEVCL` ).
    add_profile( iv_object = `TOBJ` iv_tabname = `OBJH` iv_fields =
      `OBJECTTYPE OBJCATEG CLIDEP TRCOMPLETE OBJTRANSP IMPORTABLE LUSER LDATE` ).
    add_profile( iv_object = `SUSO` iv_tabname = `TOBJ` iv_fields =
      `OCLSS FIEL1 FIEL2 FIEL3 FIEL4 FIEL5 FIEL6 FIEL7 FIEL8 FIEL9 FIEL0 BNAME CONVERSION` ).
    add_profile( iv_object = `SUSC` iv_tabname = `TOBC` iv_fields = `OCLSS` ).
    add_profile( iv_object = `CUS0` iv_tabname = `CUS_IMGACH` iv_fields =
      `C_ACTIVITY TCODE DOCU_ID ATTRIBUTES FUSER FDATE LUSER LDATE` ).
    add_profile( iv_object = `W3MI` iv_tabname = `WWWDATA` iv_fields = `RELID CHNAME TDATE TTIME TEXT` ).
  ENDMETHOD.


  METHOD add_profile.
    DATA ls_profile TYPE ty_profile.

    ls_profile-object = iv_object.
    ls_profile-tabname = iv_tabname.
    SPLIT iv_fields AT space INTO TABLE ls_profile-fields.
    DELETE ls_profile-fields WHERE table_line IS INITIAL.
    APPEND ls_profile TO mt_profiles.
  ENDMETHOD.


  METHOD field_type.
    FIELD-SYMBOLS <ls_catalog> TYPE zif_trqv_types=>ty_catalog.
    FIELD-SYMBOLS <ls_field> TYPE zif_trqv_types=>ty_field.

    READ TABLE ms_request-catalogs ASSIGNING <ls_catalog> WITH TABLE KEY tabname = iv_tabname.
    IF sy-subrc = 0.
      READ TABLE <ls_catalog>-fields ASSIGNING <ls_field> WITH KEY name = iv_field.
      IF sy-subrc = 0.
        rv_type = <ls_field>-type.
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD language_field.
    FIELD-SYMBOLS <ls_catalog> TYPE zif_trqv_types=>ty_catalog.
    FIELD-SYMBOLS <ls_field> TYPE zif_trqv_types=>ty_field.

    READ TABLE ms_request-catalogs ASSIGNING <ls_catalog> WITH TABLE KEY tabname = iv_tabname.
    IF sy-subrc = 0.
      LOOP AT <ls_catalog>-fields ASSIGNING <ls_field> WHERE type = 'L'.
        rv_field = <ls_field>-name.
        RETURN.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD rows_of.
    FIELD-SYMBOLS <ls_section> TYPE zif_trqv_types=>ty_section.

    LOOP AT it_sections ASSIGNING <ls_section> WHERE tabname = iv_tabname AND is_delete = abap_false.
      APPEND LINES OF <ls_section>-rows TO rt_rows.
    ENDLOOP.
  ENDMETHOD.


  METHOD text_of_row.
    DATA lv_field TYPE string.

    LOOP AT mt_text_fields INTO lv_field.
      rv_text = zcl_trqv_parser=>get_value( it_values = is_row-values iv_name = lv_field ).
      IF rv_text IS NOT INITIAL.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD text_in_language.
    " selected language, else English, else first text
    DATA lv_lang_field TYPE string.
    DATA lv_text TYPE string.
    DATA lv_lang TYPE string.
    DATA lv_english TYPE string.
    DATA lv_first TYPE string.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.

    lv_lang_field = language_field( iv_tabname ).
    LOOP AT it_rows ASSIGNING <ls_row>.
      lv_text = text_of_row( <ls_row> ).
      IF lv_text IS INITIAL.
        CONTINUE.
      ENDIF.
      IF lv_first IS INITIAL.
        lv_first = lv_text.
      ENDIF.
      IF lv_lang_field IS NOT INITIAL.
        lv_lang = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = lv_lang_field ).
        IF lv_lang = mv_language.
          rv_text = lv_text.
          RETURN.
        ENDIF.
        IF lv_lang = 'E' AND lv_english IS INITIAL.
          lv_english = lv_text.
        ENDIF.
      ENDIF.
    ENDLOOP.
    IF lv_english IS NOT INITIAL.
      rv_text = lv_english.
    ELSE.
      rv_text = lv_first.
    ENDIF.
  ENDMETHOD.


  METHOD description.
    DATA ls_description TYPE ty_description.

    READ TABLE mt_descriptions INTO ls_description WITH TABLE KEY pos = is_object-pos.
    IF sy-subrc = 0.
      rv_text = ls_description-text.
      RETURN.
    ENDIF.
    rv_text = compute_description( is_object ).
    ls_description-pos = is_object-pos.
    ls_description-text = rv_text.
    INSERT ls_description INTO TABLE mt_descriptions.
  ENDMETHOD.


  METHOD compute_description.
    DATA lv_tabname TYPE string.
    DATA lt_rows TYPE zif_trqv_types=>ty_rows.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.

    LOOP AT mt_text_tables INTO lv_tabname.
      lt_rows = rows_of( it_sections = is_object-sections iv_tabname = lv_tabname ).
      IF lt_rows IS INITIAL.
        CONTINUE.
      ENDIF.
      IF lv_tabname = `TRDIRT`.
        " only the program itself, not its includes
        LOOP AT lt_rows ASSIGNING <ls_row>.
          IF zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `NAME` ) <> is_object-obj_name.
            DELETE lt_rows.
          ENDIF.
        ENDLOOP.
      ENDIF.
      rv_text = text_in_language( it_rows = lt_rows iv_tabname = lv_tabname ).
      IF rv_text IS NOT INITIAL.
        RETURN.
      ENDIF.
    ENDLOOP.

    IF is_object-object = `MSAG`.
      lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `T100A` ).
      LOOP AT lt_rows ASSIGNING <ls_row>.
        rv_text = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `STEXT` ).
        IF rv_text IS NOT INITIAL.
          RETURN.
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD object_type_text.
    DATA ls_text TYPE ty_type_text.
    FIELD-SYMBOLS <ls_ko100> TYPE ko100.

    READ TABLE mt_type_texts INTO ls_text WITH TABLE KEY pgmid = iv_pgmid object = iv_object.
    IF sy-subrc = 0.
      rv_text = ls_text-text.
      RETURN.
    ENDIF.

    " object type texts (logon language) from TR_OBJECT_TABLE, read once
    IF mv_system_texts = abap_true AND mv_ko100_loaded = abap_false.
      mv_ko100_loaded = abap_true.
      CALL FUNCTION 'TR_OBJECT_TABLE'
        TABLES
          wt_object_text = mt_ko100
        EXCEPTIONS
          OTHERS         = 1.
      IF sy-subrc <> 0.
        CLEAR mt_ko100.
      ENDIF.
    ENDIF.

    READ TABLE mt_ko100 ASSIGNING <ls_ko100> WITH KEY pgmid = iv_pgmid object = iv_object.
    IF sy-subrc = 0.
      rv_text = condense( <ls_ko100>-text ).
    ENDIF.
    IF rv_text IS INITIAL.
      rv_text = iv_object.
    ENDIF.

    ls_text-pgmid = iv_pgmid.
    ls_text-object = iv_object.
    ls_text-text = rv_text.
    INSERT ls_text INTO TABLE mt_type_texts.
  ENDMETHOD.


  METHOD matches_filter.
    DATA lv_pattern TYPE string.
    DATA lv_name TYPE string.
    DATA lv_text TYPE string.

    IF iv_filter IS INITIAL.
      rv_result = abap_true.
      RETURN.
    ENDIF.
    " wildcards * and ? (ABAP CP: * and +)
    lv_pattern = to_upper( iv_filter ).
    REPLACE ALL OCCURRENCES OF '+' IN lv_pattern WITH '#+'.
    REPLACE ALL OCCURRENCES OF '?' IN lv_pattern WITH '+'.
    IF lv_pattern NA '*+'.
      lv_pattern = |*{ lv_pattern }*|.
    ENDIF.
    lv_name = to_upper( is_object-obj_name ).
    lv_text = to_upper( description( is_object ) ).
    IF lv_name CP lv_pattern OR lv_text CP lv_pattern.
      rv_result = abap_true.
    ENDIF.
  ENDMETHOD.


  METHOD is_deletion.
    IF is_object-objfunc = 'D'.
      rv_result = abap_true.
    ENDIF.
  ENDMETHOD.


  METHOD type_groups.
    DATA ls_group TYPE ty_type_group.
    DATA lv_key TYPE string.
    DATA lv_index TYPE i.
    FIELD-SYMBOLS <ls_object> TYPE zif_trqv_types=>ty_object.
    FIELD-SYMBOLS <ls_group> TYPE ty_type_group.

    LOOP AT ms_request-objects ASSIGNING <ls_object>.
      lv_index = sy-tabix.
      IF matches_filter( is_object = <ls_object> iv_filter = iv_filter ) = abap_false.
        CONTINUE.
      ENDIF.
      IF <ls_object>-pgmid = c_corr.
        lv_key = c_corr.
      ELSE.
        lv_key = |{ <ls_object>-pgmid }/{ <ls_object>-object }|.
      ENDIF.
      READ TABLE rt_groups ASSIGNING <ls_group> WITH KEY key = lv_key.
      IF sy-subrc <> 0.
        CLEAR ls_group.
        ls_group-key = lv_key.
        IF lv_key = c_corr.
          ls_group-text = `~`.
        ELSE.
          ls_group-text = object_type_text( iv_pgmid = <ls_object>-pgmid iv_object = <ls_object>-object ).
        ENDIF.
        APPEND ls_group TO rt_groups ASSIGNING <ls_group>.
      ENDIF.
      APPEND lv_index TO <ls_group>-indexes.
    ENDLOOP.

    " alphabetical by text, CORR last
    LOOP AT rt_groups ASSIGNING <ls_group> WHERE key = c_corr.
      <ls_group>-text = |{ cl_abap_char_utilities=>maxchar }|.
    ENDLOOP.
    SORT rt_groups BY text key.
    LOOP AT rt_groups ASSIGNING <ls_group> WHERE key = c_corr.
      <ls_group>-text = `Transport management`.
    ENDLOOP.
  ENDMETHOD.


  METHOD code_text.
    DATA ls_code TYPE ty_code.
    DATA lv_table TYPE string.

    lv_table = iv_tabname.
    " TRDIR attributes come from the include header
    IF lv_table = `REPOSRC` OR lv_table = `PROGDIR`.
      lv_table = `TRDIR`.
    ENDIF.
    READ TABLE mt_codes INTO ls_code WITH TABLE KEY tabname = lv_table field = iv_field value = iv_value.
    IF sy-subrc = 0.
      rv_text = ls_code-text.
    ENDIF.
  ENDMETHOD.


  METHOD format_value.
    DATA lv_type TYPE string.
    DATA lv_text TYPE string.
    DATA lv_value TYPE string.

    lv_value = iv_value.
    IF lv_value IS INITIAL.
      RETURN.
    ENDIF.

    lv_type = field_type( iv_tabname = iv_tabname iv_field = iv_field ).
    IF ( lv_type = `D` OR lv_type = `T` ) AND lv_value CO '0 '.
      RETURN.
    ENDIF.

    " look up the code before removing leading zeros (e.g. CATEGORY 00)
    lv_text = code_text( iv_tabname = iv_tabname iv_field = iv_field iv_value = lv_value ).

    IF lv_type = `N` AND lv_text IS INITIAL.
      SHIFT lv_value LEFT DELETING LEADING '0'.
      IF lv_value IS INITIAL.
        lv_value = `0`.
      ENDIF.
    ENDIF.

    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf IN lv_value WITH ` `.
    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>newline IN lv_value WITH ` `.
    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf(1) IN lv_value WITH ` `.

    IF lv_text IS NOT INITIAL.
      lv_value = |{ lv_value } ({ lv_text })|.
    ENDIF.
    IF iv_cut = abap_true AND strlen( lv_value ) > c_max_cell.
      lv_value = substring( val = lv_value off = 0 len = c_max_cell ).
    ENDIF.
    rv_value = lv_value.
  ENDMETHOD.


  METHOD add_line.
    IF iv_value IS INITIAL.
      RETURN.
    ENDIF.
    APPEND |{ pad_right( iv_text = iv_label iv_length = 24 ) }{ iv_value }| TO ct_lines.
  ENDMETHOD.


  METHOD object_details.
    DATA lv_line TYPE string.
    DATA lt_sections TYPE zif_trqv_types=>ty_sections.
    DATA lv_value TYPE string.
    FIELD-SYMBOLS <ls_value> TYPE zif_trqv_types=>ty_value.
    FIELD-SYMBOLS <ls_section> TYPE zif_trqv_types=>ty_section.

    " 1. header
    APPEND |{ is_object-pgmid } { is_object-object } { is_object-obj_name }| TO rt_lines.
    APPEND repeat( val = `=` occ = 72 ) TO rt_lines.
    add_line( EXPORTING iv_label = `Position` iv_value = |{ is_object-pos }| CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `Program ID` iv_value = is_object-pgmid CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `Object type` iv_value = |{ is_object-object } ({ object_type_text( iv_pgmid = is_object-pgmid iv_object = is_object-object ) })|
              CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `Object name` iv_value = is_object-obj_name CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `Description` iv_value = description( is_object ) CHANGING ct_lines = rt_lines ).
    IF is_deletion( is_object ) = abap_true.
      add_line( EXPORTING iv_label = `Deletion` iv_value = `X (object is deleted in the target system)` CHANGING ct_lines = rt_lines ).
    ENDIF.
    IF is_object-has_data = abap_false.
      add_line( EXPORTING iv_label = `Data` iv_value = `no object data in the data file (E071 entry only)` CHANGING ct_lines = rt_lines ).
    ENDIF.

    " 2. E071
    APPEND INITIAL LINE TO rt_lines.
    APPEND `Object list entry (E071)` TO rt_lines.
    LOOP AT is_object-e071 ASSIGNING <ls_value>
        WHERE name <> `TRKORR` AND name <> `AS4POS` AND name <> `PGMID` AND name <> `OBJECT` AND name <> `OBJ_NAME`.
      lv_value = format_value( iv_tabname = `E071` iv_field = <ls_value>-name iv_value = <ls_value>-value iv_cut = abap_false ).
      add_line( EXPORTING iv_label = |  { <ls_value>-name }| iv_value = lv_value CHANGING ct_lines = rt_lines ).
    ENDLOOP.

    " 3. TADIR
    IF is_object-tadir IS NOT INITIAL.
      APPEND INITIAL LINE TO rt_lines.
      APPEND `Object directory (TADIR)` TO rt_lines.
      LOOP AT VALUE string_table( ( `DEVCLASS` ) ( `AUTHOR` ) ( `SRCSYSTEM` ) ( `MASTERLANG` )
                                  ( `CREATED_ON` ) ( `GENFLAG` ) ( `DELFLAG` ) ( `COMPONENT` ) ) INTO lv_line.
        lv_value = format_value( iv_tabname = `TADIR` iv_field = lv_line
                                 iv_value = zcl_trqv_parser=>get_value( it_values = is_object-tadir iv_name = lv_line )
                                 iv_cut = abap_false ).
        add_line( EXPORTING iv_label = |  { lv_line }| iv_value = lv_value CHANGING ct_lines = rt_lines ).
      ENDLOOP.
    ENDIF.

    " 4. type dependent attributes
    APPEND LINES OF profile_lines( is_object ) TO rt_lines.

    " 5. type specific additions
    APPEND LINES OF type_specific_lines( is_object ) TO rt_lines.

    " 6. sections
    lt_sections = merged_sections( it_sections = is_object-sections iv_with_sources = abap_true ).
    IF lt_sections IS NOT INITIAL.
      APPEND INITIAL LINE TO rt_lines.
      APPEND `Table sections` TO rt_lines.
      LOOP AT lt_sections ASSIGNING <ls_section>.
        lv_line = |  { pad_right( iv_text = <ls_section>-tabname iv_length = 30 ) } { pad_right( iv_text = <ls_section>-mode iv_length = 5 ) }|.
        IF <ls_section>-rows IS NOT INITIAL.
          lv_line = |{ lv_line } { lines( <ls_section>-rows ) } row(s)|.
        ENDIF.
        IF <ls_section>-patterns IS NOT INITIAL.
          lv_line = |{ lv_line } { lines( <ls_section>-patterns ) } key(s)|.
        ENDIF.
        IF <ls_section>-raw_lines IS NOT INITIAL.
          lv_line = |{ lv_line } { lines( <ls_section>-raw_lines ) } line(s)|.
        ENDIF.
        APPEND lv_line TO rt_lines.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD profile_lines.
    DATA lt_rows TYPE zif_trqv_types=>ty_rows.
    DATA lt_seen TYPE string_table.
    DATA lv_line TYPE string.
    DATA lv_field TYPE string.
    DATA lv_value TYPE string.
    FIELD-SYMBOLS <ls_profile> TYPE ty_profile.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.

    LOOP AT mt_profiles ASSIGNING <ls_profile> WHERE object = is_object-object.
      lt_rows = rows_of( it_sections = is_object-sections iv_tabname = <ls_profile>-tabname ).
      CLEAR lt_seen.
      LOOP AT lt_rows ASSIGNING <ls_row>.
        CLEAR lv_line.
        LOOP AT <ls_profile>-fields INTO lv_field.
          lv_value = format_value( iv_tabname = <ls_profile>-tabname iv_field = lv_field
                                   iv_value = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = lv_field ) ).
          IF lv_value IS NOT INITIAL.
            lv_line = |{ lv_line } { lv_field }={ lv_value }|.
          ENDIF.
        ENDLOOP.
        IF lv_line IS INITIAL.
          CONTINUE.
        ENDIF.
        " only different contents
        READ TABLE lt_seen WITH KEY table_line = lv_line TRANSPORTING NO FIELDS.
        IF sy-subrc = 0.
          CONTINUE.
        ENDIF.
        APPEND lv_line TO lt_seen.
        IF lines( lt_seen ) = 1.
          APPEND INITIAL LINE TO rt_lines.
          APPEND |Attributes ({ <ls_profile>-tabname })| TO rt_lines.
        ENDIF.
        APPEND |  { condense( lv_line ) }| TO rt_lines.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD profile_values.
    DATA lt_rows TYPE zif_trqv_types=>ty_rows.
    DATA ls_value TYPE zif_trqv_types=>ty_value.
    DATA lv_field TYPE string.
    DATA ls_row TYPE zif_trqv_types=>ty_row.
    FIELD-SYMBOLS <ls_profile> TYPE ty_profile.

    LOOP AT mt_profiles ASSIGNING <ls_profile> WHERE object = is_object-object.
      lt_rows = rows_of( it_sections = is_object-sections iv_tabname = <ls_profile>-tabname ).
      CLEAR ls_row.
      READ TABLE lt_rows INTO ls_row INDEX 1.
      LOOP AT <ls_profile>-fields INTO lv_field.
        ls_value-name = |{ <ls_profile>-tabname }-{ lv_field }|.
        ls_value-value = format_value( iv_tabname = <ls_profile>-tabname iv_field = lv_field
                                       iv_value = zcl_trqv_parser=>get_value( it_values = ls_row-values iv_name = lv_field ) ).
        APPEND ls_value TO rt_values.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD type_specific_lines.
    DATA lt_rows TYPE zif_trqv_types=>ty_rows.
    DATA lt_texts TYPE zif_trqv_types=>ty_rows.
    DATA lt_matching TYPE zif_trqv_types=>ty_rows.
    DATA lv_dummy TYPE string.
    DATA lv_value TYPE string.
    DATA lv_text TYPE string.
    DATA lv_count TYPE i.
    DATA lv_attrs TYPE i.
    DATA lv_methods TYPE i.
    DATA lv_events TYPE i.
    DATA lv_types TYPE i.
    DATA lv_lines TYPE i.
    DATA lt_interfaces TYPE string_table.
    DATA lt_includes TYPE ty_includes.
    DATA ls_include TYPE ty_include.
    DATA lt_attributes TYPE zif_trqv_types=>ty_values.
    DATA lt_source TYPE string_table.
    DATA lv_source TYPE string.
    DATA lv_kind TYPE string.
    DATA lv_sqlview TYPE string.
    DATA ls_grid TYPE zif_trqv_types=>ty_grid.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.
    FIELD-SYMBOLS <ls_text> TYPE zif_trqv_types=>ty_row.
    FIELD-SYMBOLS <ls_value> TYPE zif_trqv_types=>ty_value.

    CASE is_object-object.
      WHEN `CLAS` OR `INTF`.
        lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `SEOCOMPO` ).
        LOOP AT lt_rows ASSIGNING <ls_row>.
          CASE zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `CMPTYPE` ).
            WHEN `0`.
              lv_attrs = lv_attrs + 1.
            WHEN `1`.
              lv_methods = lv_methods + 1.
            WHEN `2`.
              lv_events = lv_events + 1.
            WHEN `3`.
              lv_types = lv_types + 1.
          ENDCASE.
        ENDLOOP.
        IF lt_rows IS NOT INITIAL.
          APPEND INITIAL LINE TO rt_lines.
          APPEND `Components (SEOCOMPO)` TO rt_lines.
          APPEND |  attributes { lv_attrs }, methods { lv_methods }, events { lv_events }, types { lv_types }| TO rt_lines.
        ENDIF.
        lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `SEOMETAREL` ).
        LOOP AT lt_rows ASSIGNING <ls_row>.
          lv_value = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `REFCLSNAME` ).
          CASE zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `RELTYPE` ).
            WHEN `2`.
              APPEND INITIAL LINE TO rt_lines.
              add_line( EXPORTING iv_label = `Superclass` iv_value = lv_value CHANGING ct_lines = rt_lines ).
            WHEN `1`.
              APPEND lv_value TO lt_interfaces.
          ENDCASE.
        ENDLOOP.
        IF lt_interfaces IS NOT INITIAL.
          APPEND INITIAL LINE TO rt_lines.
          APPEND `Interfaces` TO rt_lines.
          LOOP AT lt_interfaces INTO lv_value.
            APPEND |  { lv_value }| TO rt_lines.
          ENDLOOP.
        ENDIF.

      WHEN `TABL`.
        ls_grid = fields_grid( is_object ).
        IF ls_grid-rows IS NOT INITIAL.
          APPEND INITIAL LINE TO rt_lines.
          APPEND |Fields (DD03L, { lines( ls_grid-rows ) })| TO rt_lines.
          APPEND LINES OF grid_to_text( ls_grid ) TO rt_lines.
        ENDIF.

      WHEN `DOMA`.
        lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `DD07L` ).
        lt_texts = rows_of( it_sections = is_object-sections iv_tabname = `DD07T` ).
        IF lt_rows IS NOT INITIAL.
          APPEND INITIAL LINE TO rt_lines.
          APPEND |Fixed values (DD07L, { lines( lt_rows ) })| TO rt_lines.
          LOOP AT lt_rows ASSIGNING <ls_row>.
            lv_value = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `VALPOSI` ).
            lt_matching = lt_texts.
            LOOP AT lt_matching ASSIGNING <ls_text>.
              IF zcl_trqv_parser=>get_value( it_values = <ls_text>-values iv_name = `VALPOSI` ) <> lv_value.
                DELETE lt_matching.
              ENDIF.
            ENDLOOP.
            lv_text = text_in_language( it_rows = lt_matching iv_tabname = `DD07T` ).
            APPEND |  { pad_right( iv_text = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `DOMVALUE_L` ) iv_length = 12 ) }|
                && |{ pad_right( iv_text = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `DOMVALUE_H` ) iv_length = 12 ) }|
                && lv_text TO rt_lines.
          ENDLOOP.
        ENDIF.

      WHEN `VIEW`.
        lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `DD26S` ).
        IF lt_rows IS NOT INITIAL.
          APPEND INITIAL LINE TO rt_lines.
          APPEND `Base tables (DD26S)` TO rt_lines.
          LOOP AT lt_rows ASSIGNING <ls_row>.
            APPEND |  { zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `TABNAME` ) }| TO rt_lines.
          ENDLOOP.
        ENDIF.

      WHEN `PROG`.
        lt_includes = includes( is_object ).
        IF lt_includes IS NOT INITIAL.
          READ TABLE lt_includes INTO ls_include WITH KEY name = is_object-obj_name.
          IF sy-subrc <> 0.
            READ TABLE lt_includes INTO ls_include INDEX 1.
          ENDIF.
          lt_attributes = trdir_attributes( ls_include-header ).
          IF lt_attributes IS NOT INITIAL.
            APPEND INITIAL LINE TO rt_lines.
            APPEND |Program attributes ({ ls_include-name })| TO rt_lines.
            LOOP AT lt_attributes ASSIGNING <ls_value>.
              lv_value = format_value( iv_tabname = `TRDIR` iv_field = <ls_value>-name iv_value = <ls_value>-value iv_cut = abap_false ).
              add_line( EXPORTING iv_label = |  { <ls_value>-name }| iv_value = lv_value CHANGING ct_lines = rt_lines ).
            ENDLOOP.
          ENDIF.
          CLEAR lv_lines.
          LOOP AT lt_includes INTO ls_include.
            lv_lines = lv_lines + lines( ls_include-lines ).
          ENDLOOP.
          APPEND INITIAL LINE TO rt_lines.
          add_line( EXPORTING iv_label = `Includes` iv_value = |{ lines( lt_includes ) }| CHANGING ct_lines = rt_lines ).
          add_line( EXPORTING iv_label = `Source lines` iv_value = |{ lv_lines }| CHANGING ct_lines = rt_lines ).
        ENDIF.

      WHEN `FUGR`.
        lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `TFDIR` ).
        IF lt_rows IS NOT INITIAL.
          APPEND INITIAL LINE TO rt_lines.
          APPEND |Function modules (TFDIR, { lines( lt_rows ) })| TO rt_lines.
          LOOP AT lt_rows ASSIGNING <ls_row>.
            APPEND |  { zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `FUNCNAME` ) }| TO rt_lines.
          ENDLOOP.
        ENDIF.

      WHEN `MSAG`.
        lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `T100` ).
        lv_count = lines( lt_rows ).
        APPEND INITIAL LINE TO rt_lines.
        add_line( EXPORTING iv_label = `Messages (T100)` iv_value = |{ lv_count }| CHANGING ct_lines = rt_lines ).

      WHEN `DDLS`.
        lt_source = cds_source( is_object ).
        IF lt_source IS NOT INITIAL.
          CONCATENATE LINES OF lt_source INTO lv_source SEPARATED BY ` `.
          lv_source = to_lower( lv_source ).
          FIND FIRST OCCURRENCE OF REGEX `define\s+(root\s+)?(view\s+entity|view|table\s+function|abstract\s+entity|custom\s+entity|transient\s+view\s+entity|hierarchy)`
            IN lv_source SUBMATCHES lv_dummy lv_kind.
          IF sy-subrc = 0.
            CONDENSE lv_kind.
            lv_kind = |define { lv_kind }|.
          ENDIF.
          CONCATENATE LINES OF lt_source INTO lv_source SEPARATED BY ` `.
          FIND FIRST OCCURRENCE OF REGEX `@AbapCatalog\.sqlViewName\s*:\s*'([^']*)'` IN lv_source
            SUBMATCHES lv_sqlview IGNORING CASE.
          APPEND INITIAL LINE TO rt_lines.
          add_line( EXPORTING iv_label = `CDS kind` iv_value = lv_kind CHANGING ct_lines = rt_lines ).
          IF lv_sqlview IS NOT INITIAL.
            add_line( EXPORTING iv_label = `SQL view` iv_value = |{ to_upper( lv_sqlview ) } (classic CDS view with SQL view)| CHANGING ct_lines = rt_lines ).
          ENDIF.
          add_line( EXPORTING iv_label = `Source lines` iv_value = |{ lines( lt_source ) }| CHANGING ct_lines = rt_lines ).
          CLEAR lv_dummy.
        ENDIF.

      WHEN `TABU` OR `TDAT` OR `VDAT` OR `CDAT`.
        ls_grid = keys_grid( is_object ).
        IF ls_grid-rows IS NOT INITIAL.
          APPEND INITIAL LINE TO rt_lines.
          APPEND |Keys (E071K, { lines( ls_grid-rows ) })| TO rt_lines.
          APPEND LINES OF grid_to_text( ls_grid ) TO rt_lines.
        ENDIF.
    ENDCASE.
  ENDMETHOD.


  METHOD fields_grid.
    DATA lt_rows TYPE zif_trqv_types=>ty_rows.
    DATA lt_cells TYPE string_table.
    DATA lv_field TYPE string.
    DATA lv_rollname TYPE string.
    TYPES:
      BEGIN OF ty_sorted,
        position TYPE i,
        cells    TYPE string_table,
      END OF ty_sorted.
    DATA lt_sorted TYPE STANDARD TABLE OF ty_sorted WITH DEFAULT KEY.
    DATA ls_sorted TYPE ty_sorted.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.

    rs_grid-title = `Fields (DD03L)`.
    rs_grid-columns = VALUE #( ( `KEY` ) ( `FIELDNAME` ) ( `DATA ELEMENT` ) ( `DATATYPE` ) ( `LENG` ) ( `DECIMALS` ) ( `CHECKTABLE` ) ).
    lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `DD03L` ).
    LOOP AT lt_rows ASSIGNING <ls_row>.
      CLEAR lt_cells.
      lv_field = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `FIELDNAME` ).
      IF lv_field CP '.INCLU*' OR lv_field CP '.APPEND*'.
        lv_rollname = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `PRECFIELD` ).
      ELSE.
        lv_rollname = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `ROLLNAME` ).
      ENDIF.
      APPEND zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `KEYFLAG` ) TO lt_cells.
      APPEND lv_field TO lt_cells.
      APPEND lv_rollname TO lt_cells.
      APPEND zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `DATATYPE` ) TO lt_cells.
      APPEND format_value( iv_tabname = `DD03L` iv_field = `LENG` iv_value = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `LENG` ) ) TO lt_cells.
      APPEND format_value( iv_tabname = `DD03L` iv_field = `DECIMALS` iv_value = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `DECIMALS` ) ) TO lt_cells.
      APPEND zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `CHECKTABLE` ) TO lt_cells.
      ls_sorted-position = to_int( zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `POSITION` ) ).
      ls_sorted-cells = lt_cells.
      APPEND ls_sorted TO lt_sorted.
    ENDLOOP.
    SORT lt_sorted BY position.
    LOOP AT lt_sorted INTO ls_sorted.
      APPEND ls_sorted-cells TO rs_grid-rows.
    ENDLOOP.
  ENDMETHOD.


  METHOD keys_grid.
    DATA lt_cells TYPE string_table.
    FIELD-SYMBOLS <ls_section> TYPE zif_trqv_types=>ty_section.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.

    rs_grid-title = `Keys (E071K)`.
    rs_grid-columns = VALUE #( ( `OBJNAME` ) ( `TABKEY` ) ( `SORTFLAG` ) ( `FLAG` ) ( `LANG` ) ).
    LOOP AT ms_request-header_sections ASSIGNING <ls_section> WHERE tabname = `E071K`.
      LOOP AT <ls_section>-rows ASSIGNING <ls_row>.
        IF zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `MASTERNAME` ) <> is_object-obj_name
            OR zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `MASTERTYPE` ) <> is_object-object.
          CONTINUE.
        ENDIF.
        CLEAR lt_cells.
        APPEND zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `OBJNAME` ) TO lt_cells.
        APPEND zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `TABKEY` ) TO lt_cells.
        APPEND zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `SORTFLAG` ) TO lt_cells.
        APPEND zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `FLAG` ) TO lt_cells.
        APPEND zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `LANG` ) TO lt_cells.
        APPEND lt_cells TO rs_grid-rows.
      ENDLOOP.
    ENDLOOP.
    finalize_grid( CHANGING cs_grid = rs_grid ).
  ENDMETHOD.


  METHOD merged_sections.
    DATA ls_section TYPE zif_trqv_types=>ty_section.
    FIELD-SYMBOLS <ls_section> TYPE zif_trqv_types=>ty_section.
    FIELD-SYMBOLS <ls_merged> TYPE zif_trqv_types=>ty_section.

    LOOP AT it_sections ASSIGNING <ls_section>.
      IF iv_with_sources = abap_false AND <ls_section>-tabname = `ABAPREADREPOS`.
        CONTINUE.
      ENDIF.
      IF <ls_section>-is_delete = abap_true AND <ls_section>-rows IS INITIAL
          AND <ls_section>-patterns IS INITIAL AND <ls_section>-raw_lines IS INITIAL.
        CONTINUE.
      ENDIF.
      READ TABLE rt_sections ASSIGNING <ls_merged>
        WITH KEY tabname = <ls_section>-tabname mode = <ls_section>-mode.
      IF sy-subrc <> 0.
        ls_section = <ls_section>.
        APPEND ls_section TO rt_sections.
      ELSE.
        APPEND LINES OF <ls_section>-rows TO <ls_merged>-rows.
        APPEND LINES OF <ls_section>-patterns TO <ls_merged>-patterns.
        APPEND LINES OF <ls_section>-raw_lines TO <ls_merged>-raw_lines.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD section_grid.
    DATA lt_cells TYPE string_table.
    DATA lv_position_col TYPE i.
    DATA lv_first_key TYPE i.
    DATA lv_line TYPE string.
    TYPES:
      BEGIN OF ty_sorted,
        position TYPE i,
        index    TYPE i,
        cells    TYPE string_table,
      END OF ty_sorted.
    DATA lt_sorted TYPE STANDARD TABLE OF ty_sorted WITH DEFAULT KEY.
    DATA ls_sorted TYPE ty_sorted.
    FIELD-SYMBOLS <ls_catalog> TYPE zif_trqv_types=>ty_catalog.
    FIELD-SYMBOLS <ls_field> TYPE zif_trqv_types=>ty_field.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.

    rs_grid-title = |{ is_section-tabname } ({ is_section-mode })|.
    IF is_section-selkey IS NOT INITIAL AND is_section-rows IS INITIAL.
      rs_grid-title = |{ rs_grid-title } { is_section-selkey }|.
    ENDIF.

    READ TABLE ms_request-catalogs ASSIGNING <ls_catalog> WITH TABLE KEY tabname = is_section-tabname.
    IF sy-subrc = 0 AND is_section-rows IS NOT INITIAL.
      LOOP AT <ls_catalog>-fields ASSIGNING <ls_field> WHERE type <> 'A'.
        APPEND <ls_field>-name TO rs_grid-columns.
        IF <ls_field>-name = `POSITION`.
          lv_position_col = lines( rs_grid-columns ).
        ENDIF.
        IF <ls_field>-is_key = abap_true AND lv_first_key = 0.
          lv_first_key = lines( rs_grid-columns ).
        ENDIF.
      ENDLOOP.

      LOOP AT is_section-rows ASSIGNING <ls_row>.
        CLEAR ls_sorted.
        ls_sorted-index = sy-tabix.
        LOOP AT <ls_catalog>-fields ASSIGNING <ls_field> WHERE type <> 'A'.
          APPEND format_value( iv_tabname = is_section-tabname iv_field = <ls_field>-name
                               iv_value = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = <ls_field>-name ) )
            TO ls_sorted-cells.
        ENDLOOP.
        IF lv_position_col > 0.
          ls_sorted-position = to_int( zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `POSITION` ) ).
        ENDIF.
        APPEND ls_sorted TO lt_sorted.
      ENDLOOP.
      IF lv_position_col > 0.
        SORT lt_sorted BY position index.
      ENDIF.
      LOOP AT lt_sorted INTO ls_sorted.
        APPEND ls_sorted-cells TO rs_grid-rows.
      ENDLOOP.
      finalize_grid( EXPORTING iv_drop_first_key = abap_true
                               iv_obj_name       = iv_obj_name
                               iv_first_key      = lv_first_key
                     CHANGING  cs_grid           = rs_grid ).
    ELSEIF is_section-patterns IS NOT INITIAL.
      rs_grid-columns = VALUE #( ( `KEY` ) ).
      LOOP AT is_section-patterns INTO lv_line.
        CLEAR lt_cells.
        APPEND lv_line TO lt_cells.
        APPEND lt_cells TO rs_grid-rows.
      ENDLOOP.
    ELSEIF is_section-raw_lines IS NOT INITIAL.
      rs_grid-columns = VALUE #( ( `LINE` ) ).
      LOOP AT is_section-raw_lines INTO lv_line.
        CLEAR lt_cells.
        APPEND lv_line TO lt_cells.
        APPEND lt_cells TO rs_grid-rows.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD finalize_grid.
    " drop empty columns, first key column with object name only,
    " move values equal in all rows to the common list, single row flag
    DATA lt_keep TYPE STANDARD TABLE OF abap_bool WITH DEFAULT KEY.
    DATA lv_col TYPE i.
    DATA lv_cols TYPE i.
    DATA lv_value TYPE string.
    DATA lv_first TYPE string.
    DATA lv_all_empty TYPE abap_bool.
    DATA lv_all_same TYPE abap_bool.
    DATA lv_all_objname TYPE abap_bool.
    DATA lt_new_columns TYPE string_table.
    DATA lt_new_row TYPE string_table.
    DATA lt_new_rows LIKE cs_grid-rows.
    DATA ls_common TYPE zif_trqv_types=>ty_value.
    DATA lv_rows TYPE i.
    DATA lv_row TYPE i.
    DATA lv_index TYPE i.
    FIELD-SYMBOLS <lt_row> TYPE string_table.

    lv_cols = lines( cs_grid-columns ).
    lv_rows = lines( cs_grid-rows ).
    IF lv_rows = 0.
      RETURN.
    ENDIF.

    lv_col = 1.
    WHILE lv_col <= lv_cols.
      lv_all_empty = abap_true.
      lv_all_same = abap_true.
      lv_all_objname = abap_true.
      CLEAR: lv_first, lv_row.
      LOOP AT cs_grid-rows ASSIGNING <lt_row>.
        lv_row = lv_row + 1.
        CLEAR lv_value.
        READ TABLE <lt_row> INTO lv_value INDEX lv_col.
        IF lv_value IS NOT INITIAL AND lv_value <> `0`.
          lv_all_empty = abap_false.
        ENDIF.
        IF lv_row = 1.
          lv_first = lv_value.
        ELSEIF lv_value <> lv_first.
          lv_all_same = abap_false.
        ENDIF.
        IF lv_value <> iv_obj_name.
          lv_all_objname = abap_false.
        ENDIF.
      ENDLOOP.

      IF lv_all_empty = abap_true.
        APPEND abap_false TO lt_keep.
      ELSEIF iv_drop_first_key = abap_true AND lv_col = iv_first_key
          AND iv_obj_name IS NOT INITIAL AND lv_all_objname = abap_true.
        APPEND abap_false TO lt_keep.
      ELSEIF lv_rows > 1 AND lv_all_same = abap_true.
        ls_common-name = cs_grid-columns[ lv_col ].
        ls_common-value = lv_first.
        APPEND ls_common TO cs_grid-common.
        APPEND abap_false TO lt_keep.
      ELSE.
        APPEND abap_true TO lt_keep.
      ENDIF.
      lv_col = lv_col + 1.
    ENDWHILE.

    LOOP AT cs_grid-columns INTO lv_value.
      lv_index = sy-tabix.
      IF lt_keep[ lv_index ] = abap_true.
        APPEND lv_value TO lt_new_columns.
      ENDIF.
    ENDLOOP.
    LOOP AT cs_grid-rows ASSIGNING <lt_row>.
      CLEAR lt_new_row.
      LOOP AT <lt_row> INTO lv_value.
        lv_index = sy-tabix.
        IF lv_index <= lines( lt_keep ) AND lt_keep[ lv_index ] = abap_true.
          APPEND lv_value TO lt_new_row.
        ENDIF.
      ENDLOOP.
      APPEND lt_new_row TO lt_new_rows.
    ENDLOOP.
    cs_grid-columns = lt_new_columns.
    cs_grid-rows = lt_new_rows.
    IF lv_rows = 1.
      cs_grid-single = abap_true.
    ENDIF.
  ENDMETHOD.


  METHOD type_grid.
    DATA lv_index TYPE i.
    DATA lt_cells TYPE string_table.
    DATA lt_profile TYPE zif_trqv_types=>ty_values.
    DATA lt_names TYPE string_table.
    DATA lv_name TYPE string.
    DATA lv_short TYPE string.
    DATA lv_tab TYPE string.
    DATA lv_count TYPE i.
    DATA lt_tadir TYPE string_table.
    FIELD-SYMBOLS <ls_object> TYPE zif_trqv_types=>ty_object.
    FIELD-SYMBOLS <ls_value> TYPE zif_trqv_types=>ty_value.

    rs_grid-title = is_group-text.
    lt_tadir = VALUE #( ( `DEVCLASS` ) ( `AUTHOR` ) ( `SRCSYSTEM` ) ( `MASTERLANG` ) ( `CREATED_ON` ) ).

    " column names of the profile fields: FIELD, or TABLE-FIELD if not unique
    READ TABLE is_group-indexes INTO lv_index INDEX 1.
    IF sy-subrc = 0.
      READ TABLE ms_request-objects ASSIGNING <ls_object> INDEX lv_index.
      lt_profile = profile_values( <ls_object> ).
    ENDIF.
    rs_grid-columns = VALUE #( ( `OBJECT` ) ( `DESCRIPTION` ) ).
    APPEND LINES OF lt_tadir TO rs_grid-columns.
    LOOP AT lt_profile ASSIGNING <ls_value>.
      SPLIT <ls_value>-name AT '-' INTO lv_tab lv_short.
      lv_count = 0.
      LOOP AT lt_profile TRANSPORTING NO FIELDS WHERE name CP |*-{ lv_short }|.
        lv_count = lv_count + 1.
      ENDLOOP.
      READ TABLE lt_tadir WITH KEY table_line = lv_short TRANSPORTING NO FIELDS.
      IF sy-subrc = 0.
        lv_count = lv_count + 1.
      ENDIF.
      IF lv_count > 1.
        lv_name = <ls_value>-name.
      ELSE.
        lv_name = lv_short.
      ENDIF.
      APPEND lv_name TO lt_names.
    ENDLOOP.
    APPEND LINES OF lt_names TO rs_grid-columns.
    APPEND `DELETION` TO rs_grid-columns.

    LOOP AT is_group-indexes INTO lv_index.
      READ TABLE ms_request-objects ASSIGNING <ls_object> INDEX lv_index.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      CLEAR lt_cells.
      APPEND <ls_object>-obj_name TO lt_cells.
      APPEND format_value( iv_tabname = `` iv_field = `` iv_value = description( <ls_object> ) ) TO lt_cells.
      LOOP AT lt_tadir INTO lv_name.
        APPEND format_value( iv_tabname = `TADIR` iv_field = lv_name
                             iv_value = zcl_trqv_parser=>get_value( it_values = <ls_object>-tadir iv_name = lv_name ) ) TO lt_cells.
      ENDLOOP.
      lt_profile = profile_values( <ls_object> ).
      LOOP AT lt_profile ASSIGNING <ls_value>.
        APPEND <ls_value>-value TO lt_cells.
      ENDLOOP.
      " objects without data have no profile values: fill up
      WHILE lines( lt_cells ) < lines( rs_grid-columns ) - 1.
        APPEND INITIAL LINE TO lt_cells.
      ENDWHILE.
      IF is_deletion( <ls_object> ) = abap_true.
        APPEND `X` TO lt_cells.
      ELSE.
        APPEND `` TO lt_cells.
      ENDIF.
      APPEND lt_cells TO rs_grid-rows.
    ENDLOOP.

    finalize_grid( CHANGING cs_grid = rs_grid ).
    " the object name always stays visible
    IF lines( rs_grid-rows ) = 1.
      rs_grid-single = abap_true.
    ENDIF.
  ENDMETHOD.


  METHOD grid_to_text.
    DATA lt_widths TYPE STANDARD TABLE OF i WITH DEFAULT KEY.
    DATA lv_width TYPE i.
    DATA lv_line TYPE string.
    DATA lv_value TYPE string.
    DATA lv_col TYPE i.
    DATA lv_label_width TYPE i.
    FIELD-SYMBOLS <lt_row> TYPE string_table.
    FIELD-SYMBOLS <ls_common> TYPE zif_trqv_types=>ty_value.
    FIELD-SYMBOLS <lv_width> TYPE i.

    IF is_grid-common IS NOT INITIAL.
      lv_line = `  equal in all rows:`.
      LOOP AT is_grid-common ASSIGNING <ls_common>.
        lv_line = |{ lv_line } { <ls_common>-name }={ <ls_common>-value }|.
      ENDLOOP.
      APPEND lv_line TO rt_lines.
    ENDIF.

    IF is_grid-single = abap_true.
      READ TABLE is_grid-rows ASSIGNING <lt_row> INDEX 1.
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
      LOOP AT is_grid-columns INTO lv_value.
        IF strlen( lv_value ) > lv_label_width.
          lv_label_width = strlen( lv_value ).
        ENDIF.
      ENDLOOP.
      LOOP AT is_grid-columns INTO lv_value.
        lv_col = sy-tabix.
        CLEAR lv_line.
        READ TABLE <lt_row> INTO lv_line INDEX lv_col.
        APPEND |  { pad_right( iv_text = lv_value iv_length = lv_label_width + 2 ) }{ lv_line }| TO rt_lines.
      ENDLOOP.
      RETURN.
    ENDIF.

    LOOP AT is_grid-columns INTO lv_value.
      APPEND strlen( lv_value ) TO lt_widths.
    ENDLOOP.
    LOOP AT is_grid-rows ASSIGNING <lt_row>.
      LOOP AT <lt_row> INTO lv_value.
        lv_col = sy-tabix.
        READ TABLE lt_widths ASSIGNING <lv_width> INDEX lv_col.
        IF sy-subrc = 0 AND strlen( lv_value ) > <lv_width>.
          <lv_width> = strlen( lv_value ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    CLEAR lv_line.
    LOOP AT is_grid-columns INTO lv_value.
      lv_width = lt_widths[ sy-tabix ].
      lv_line = |{ lv_line }{ pad_right( iv_text = lv_value iv_length = lv_width + 2 ) }|.
    ENDLOOP.
    APPEND |  { lv_line }| TO rt_lines.
    LOOP AT is_grid-rows ASSIGNING <lt_row>.
      CLEAR lv_line.
      LOOP AT <lt_row> INTO lv_value.
        lv_col = sy-tabix.
        READ TABLE lt_widths INTO lv_width INDEX lv_col.
        lv_line = |{ lv_line }{ pad_right( iv_text = lv_value iv_length = lv_width + 2 ) }|.
      ENDLOOP.
      APPEND |  { lv_line }| TO rt_lines.
    ENDLOOP.
  ENDMETHOD.


  METHOD request_description.
    rv_text = text_in_language( it_rows    = rows_of( it_sections = ms_request-header_sections iv_tabname = `E07T` )
                                iv_tabname = `E07T` ).
  ENDMETHOD.


  METHOD request_details.
    DATA lt_rows TYPE zif_trqv_types=>ty_rows.
    DATA ls_row TYPE zif_trqv_types=>ty_row.
    DATA lv_value TYPE string.
    DATA lv_line TYPE string.
    DATA lv_field TYPE string.
    DATA lv_components TYPE i.
    DATA ls_step TYPE zif_trqv_types=>ty_cofile_step.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.
    FIELD-SYMBOLS <ls_value> TYPE zif_trqv_types=>ty_value.

    APPEND |Transport request { ms_request-trkorr }| TO rt_lines.
    APPEND repeat( val = `=` occ = 72 ) TO rt_lines.

    lt_rows = rows_of( it_sections = ms_request-header_sections iv_tabname = `E070` ).
    READ TABLE lt_rows INTO ls_row INDEX 1.
    add_line( EXPORTING iv_label = `Request` iv_value = ms_request-trkorr CHANGING ct_lines = rt_lines ).
    lt_rows = rows_of( it_sections = ms_request-header_sections iv_tabname = `E07T` ).
    lv_value = text_in_language( it_rows = lt_rows iv_tabname = `E07T` ).
    add_line( EXPORTING iv_label = `Description` iv_value = lv_value CHANGING ct_lines = rt_lines ).
    LOOP AT VALUE string_table( ( `TRFUNCTION` ) ( `TRSTATUS` ) ( `KORRDEV` ) ( `AS4USER` ) ( `AS4DATE` )
                                ( `AS4TIME` ) ( `TARSYSTEM` ) ( `STRKORR` ) ) INTO lv_field.
      lv_value = format_value( iv_tabname = `E070` iv_field = lv_field
                               iv_value = zcl_trqv_parser=>get_value( it_values = ls_row-values iv_name = lv_field )
                               iv_cut = abap_false ).
      CASE lv_field.
        WHEN `TRFUNCTION`.
          lv_line = `Type`.
        WHEN `TRSTATUS`.
          lv_line = `Status`.
        WHEN `KORRDEV`.
          lv_line = `Category (KORRDEV)`.
        WHEN `AS4USER`.
          lv_line = `Owner`.
        WHEN `AS4DATE`.
          lv_line = `Last changed on`.
        WHEN `AS4TIME`.
          lv_line = `Last changed at`.
        WHEN `TARSYSTEM`.
          lv_line = `Target system`.
        WHEN `STRKORR`.
          lv_line = `Higher-level request`.
      ENDCASE.
      add_line( EXPORTING iv_label = lv_line iv_value = lv_value CHANGING ct_lines = rt_lines ).
    ENDLOOP.

    " export information from the comments
    IF ms_request-comments IS NOT INITIAL.
      APPEND INITIAL LINE TO rt_lines.
      APPEND `Export information` TO rt_lines.
      LOOP AT ms_request-comments INTO lv_line.
        APPEND |  { lv_line }| TO rt_lines.
      ENDLOOP.
    ENDIF.

    " E070A attributes (SAPCOMPONENT only counted)
    lt_rows = rows_of( it_sections = ms_request-header_sections iv_tabname = `E070A` ).
    IF lt_rows IS NOT INITIAL.
      APPEND INITIAL LINE TO rt_lines.
      APPEND `Attributes (E070A)` TO rt_lines.
      LOOP AT lt_rows ASSIGNING <ls_row>.
        lv_field = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `ATTRIBUTE` ).
        IF lv_field = `SAPCOMPONENT`.
          lv_components = lv_components + 1.
          CONTINUE.
        ENDIF.
        add_line( EXPORTING iv_label = |  { lv_field }|
                            iv_value = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `REFERENCE` )
                  CHANGING ct_lines = rt_lines ).
      ENDLOOP.
      IF lv_components > 0.
        add_line( EXPORTING iv_label = `  SAPCOMPONENT` iv_value = |{ lv_components } entries| CHANGING ct_lines = rt_lines ).
      ENDIF.
    ENDIF.

    " E070C
    lt_rows = rows_of( it_sections = ms_request-header_sections iv_tabname = `E070C` ).
    IF lt_rows IS NOT INITIAL.
      APPEND INITIAL LINE TO rt_lines.
      APPEND `Client data (E070C)` TO rt_lines.
      READ TABLE lt_rows INTO ls_row INDEX 1.
      LOOP AT ls_row-values ASSIGNING <ls_value> WHERE name <> `TRKORR`.
        add_line( EXPORTING iv_label = |  { <ls_value>-name }|
                            iv_value = format_value( iv_tabname = `E070C` iv_field = <ls_value>-name iv_value = <ls_value>-value iv_cut = abap_false )
                  CHANGING ct_lines = rt_lines ).
      ENDLOOP.
    ENDIF.

    " documentation
    lt_rows = rows_of( it_sections = ms_request-header_sections iv_tabname = `DOKTL` ).
    IF lt_rows IS NOT INITIAL.
      APPEND INITIAL LINE TO rt_lines.
      APPEND `Documentation` TO rt_lines.
      LOOP AT lt_rows ASSIGNING <ls_row>.
        lv_value = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `DOKTEXT` ).
        APPEND |  { lv_value }| TO rt_lines.
      ENDLOOP.
    ENDIF.

    " import steps from the cofile
    APPEND INITIAL LINE TO rt_lines.
    IF ms_request-cofile-found = abap_true.
      APPEND |Import steps (cofile { ms_request-cofile_file })| TO rt_lines.
      IF ms_request-cofile-header IS NOT INITIAL.
        APPEND |  { ms_request-cofile-header }| TO rt_lines.
      ENDIF.
      LOOP AT ms_request-cofile-steps INTO ls_step.
        APPEND |  { ls_step-sid } { ls_step-step } { pad_right( iv_text = ls_step-step_text iv_length = 38 ) } RC { ls_step-rc } { ls_step-timestamp } { ls_step-rest }| TO rt_lines.
      ENDLOOP.
    ELSE.
      APPEND `Import steps: no cofile found` TO rt_lines.
    ENDIF.

    " statistics
    APPEND INITIAL LINE TO rt_lines.
    APPEND `Statistics` TO rt_lines.
    add_line( EXPORTING iv_label = `  Data file` iv_value = ms_request-data_file CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `  Encoding` iv_value = ms_request-encoding CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `  Blocks` iv_value = |{ ms_request-statistics-blocks }| CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `  Bytes compressed` iv_value = |{ ms_request-statistics-bytes_packed }| CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `  Bytes unpacked` iv_value = |{ ms_request-statistics-bytes_unpacked }| CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `  Decompression` iv_value = |CL_ABAP_GZIP { ms_request-statistics-gzip_blocks }, own inflate { ms_request-statistics-own_blocks } block(s)| CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `  Records` iv_value = |{ ms_request-statistics-records }| CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `  Catalogs` iv_value = |{ ms_request-statistics-catalogs }| CHANGING ct_lines = rt_lines ).
    add_line( EXPORTING iv_label = `  Objects` iv_value = |{ lines( ms_request-objects ) }| CHANGING ct_lines = rt_lines ).
    IF ms_request-statistics-unknown > 0.
      add_line( EXPORTING iv_label = `  Unknown records` iv_value = |{ ms_request-statistics-unknown } ({ ms_request-statistics-unknown_ids })| CHANGING ct_lines = rt_lines ).
    ENDIF.
  ENDMETHOD.


  METHOD includes.
    DATA ls_include TYPE ty_include.
    DATA lt_words TYPE string_table.
    FIELD-SYMBOLS <ls_section> TYPE zif_trqv_types=>ty_section.

    LOOP AT is_object-sections ASSIGNING <ls_section> WHERE tabname = `ABAPREADREPOS` AND is_delete = abap_false.
      " sections with header only have no source
      IF lines( <ls_section>-raw_lines ) <= 1.
        CONTINUE.
      ENDIF.
      CLEAR ls_include.
      SPLIT condense( <ls_section>-selkey ) AT space INTO TABLE lt_words.
      DELETE lt_words WHERE table_line IS INITIAL.
      IF lt_words IS INITIAL.
        CONTINUE.
      ENDIF.
      ls_include-name = lt_words[ 1 ].
      IF lines( lt_words ) >= 3.
        ls_include-clsname = lt_words[ 2 ].
        ls_include-method = lt_words[ lines( lt_words ) ].
      ENDIF.
      ls_include-header = <ls_section>-raw_lines[ 1 ].
      ls_include-lines = <ls_section>-raw_lines.
      DELETE ls_include-lines INDEX 1.
      APPEND ls_include TO rt_includes.
    ENDLOOP.
  ENDMETHOD.


  METHOD trdir_attributes.
    DATA ls_value TYPE zif_trqv_types=>ty_value.
    DATA lv_offset TYPE i.
    DATA lv_width TYPE i.
    DATA lv_len TYPE i.
    DATA lv_divisor TYPE i VALUE 2.
    FIELD-SYMBOLS <ls_catalog> TYPE zif_trqv_types=>ty_catalog.
    FIELD-SYMBOLS <ls_field> TYPE zif_trqv_types=>ty_field.

    READ TABLE ms_request-catalogs ASSIGNING <ls_catalog> WITH TABLE KEY tabname = `TRDIR`.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    IF ms_request-encoding = zif_trqv_types=>c_encoding-cp1252.
      lv_divisor = 1.
    ENDIF.

    lv_len = strlen( iv_header ).
    LOOP AT <ls_catalog>-fields ASSIGNING <ls_field> WHERE name <> `NAME`.
      lv_width = <ls_field>-length / lv_divisor.
      CLEAR ls_value.
      ls_value-name = <ls_field>-name.
      IF lv_offset < lv_len.
        IF lv_offset + lv_width > lv_len.
          ls_value-value = substring( val = iv_header off = lv_offset ).
        ELSE.
          ls_value-value = substring( val = iv_header off = lv_offset len = lv_width ).
        ENDIF.
        CONDENSE ls_value-value.
      ENDIF.
      IF ls_value-value IS NOT INITIAL.
        APPEND ls_value TO rt_values.
      ENDIF.
      lv_offset = lv_offset + lv_width.
    ENDLOOP.
  ENDMETHOD.


  METHOD has_real_code.
    " more than the generated comment lines *"*
    DATA lv_line TYPE string.

    LOOP AT it_lines INTO lv_line.
      IF lv_line CO ` `.
        CONTINUE.
      ENDIF.
      IF strlen( lv_line ) >= 3 AND substring( val = lv_line off = 0 len = 3 ) = `*"*`.
        CONTINUE.
      ENDIF.
      rv_result = abap_true.
      RETURN.
    ENDLOOP.
  ENDMETHOD.


  METHOD sources.
    DATA lt_includes TYPE ty_includes.
    DATA ls_include TYPE ty_include.
    DATA ls_source TYPE zif_trqv_types=>ty_source.
    DATA lv_base TYPE string.
    DATA lv_type TYPE string.

    lv_base = abapgit_name( is_object-obj_name ).
    lv_type = to_lower( is_object-object ).

    IF is_object-object = `DDLS`.
      ls_source-kind = `CDS`.
      ls_source-name = `DDL source`.
      ls_source-lines = cds_source( is_object ).
      ls_source-filename = |{ lv_base }.ddls.asddls|.
      IF ls_source-lines IS NOT INITIAL.
        APPEND ls_source TO rt_sources.
      ENDIF.
      RETURN.
    ENDIF.

    lt_includes = includes( is_object ).
    IF lt_includes IS INITIAL.
      RETURN.
    ENDIF.

    CASE is_object-object.
      WHEN `CLAS`.
        rt_sources = class_sources( is_object = is_object it_includes = lt_includes ).
      WHEN `FUGR`.
        rt_sources = function_sources( is_object = is_object it_includes = lt_includes ).
      WHEN `INTF`.
        LOOP AT lt_includes INTO ls_include.
          CLEAR ls_source.
          ls_source-include = ls_include-name.
          ls_source-lines = ls_include-lines.
          IF ls_include-name CP '*IU'.
            ls_source-kind = `INTERFACE`.
            ls_source-name = `Source`.
            ls_source-filename = |{ lv_base }.intf.abap|.
          ELSEIF ls_include-name CP '*IP'.
            CONTINUE.
          ELSE.
            ls_source-kind = `INCLUDE`.
            ls_source-name = ls_include-name.
          ENDIF.
          APPEND ls_source TO rt_sources.
        ENDLOOP.
      WHEN OTHERS.
        LOOP AT lt_includes INTO ls_include.
          CLEAR ls_source.
          ls_source-include = ls_include-name.
          ls_source-lines = ls_include-lines.
          ls_source-kind = `INCLUDE`.
          IF ls_include-method IS NOT INITIAL.
            ls_source-kind = `METHOD`.
            ls_source-name = ls_include-method.
          ELSEIF lines( lt_includes ) = 1.
            ls_source-name = `Source`.
          ELSE.
            ls_source-name = ls_include-name.
          ENDIF.
          IF is_object-object = `PROG` OR is_object-object = `REPS`.
            ls_source-filename = |{ abapgit_name( ls_include-name ) }.prog.abap|.
          ELSE.
            ls_source-filename = |{ lv_base }.{ lv_type }.{ abapgit_name( ls_include-name ) }.abap|.
          ENDIF.
          APPEND ls_source TO rt_sources.
        ENDLOOP.
    ENDCASE.
  ENDMETHOD.


  METHOD class_sources.
    DATA ls_include TYPE ty_include.
    DATA ls_source TYPE zif_trqv_types=>ty_source.
    DATA lv_prefix TYPE c LENGTH 30.
    DATA lv_suffix TYPE string.
    DATA lv_base TYPE string.
    DATA lt_cu TYPE string_table.
    DATA lt_co TYPE string_table.
    DATA lt_ci TYPE string_table.
    DATA lv_has_cu TYPE abap_bool.
    DATA lt_methods TYPE ty_includes.
    DATA lt_definition TYPE string_table.
    DATA lt_full TYPE string_table.
    DATA lt_others TYPE zif_trqv_types=>ty_sources.

    lv_base = abapgit_name( is_object-obj_name ).
    " include names: class name padded with '=' to 30 characters + suffix
    lv_prefix = is_object-obj_name.
    TRANSLATE lv_prefix USING ' ='.

    LOOP AT it_includes INTO ls_include.
      IF strlen( ls_include-name ) > 30 AND substring( val = ls_include-name off = 0 len = 30 ) = lv_prefix.
        lv_suffix = substring( val = ls_include-name off = 30 ).
      ELSE.
        lv_suffix = ``.
      ENDIF.

      CLEAR ls_source.
      ls_source-include = ls_include-name.
      ls_source-lines = ls_include-lines.

      CASE lv_suffix.
        WHEN `CU`.
          lt_cu = ls_include-lines.
          lv_has_cu = abap_true.
        WHEN `CO`.
          lt_co = ls_include-lines.
        WHEN `CI`.
          lt_ci = ls_include-lines.
        WHEN `CP` OR `CT`.
          " generated frame program: not shown
          CONTINUE.
        WHEN `CCDEF`.
          IF has_real_code( ls_include-lines ) = abap_true.
            ls_source-kind = `LOCAL_DEF`.
            ls_source-name = `Local definitions`.
            ls_source-filename = |{ lv_base }.clas.locals_def.abap|.
            APPEND ls_source TO lt_others.
          ENDIF.
        WHEN `CCIMP`.
          IF has_real_code( ls_include-lines ) = abap_true.
            ls_source-kind = `LOCAL_IMP`.
            ls_source-name = `Local classes`.
            ls_source-filename = |{ lv_base }.clas.locals_imp.abap|.
            APPEND ls_source TO lt_others.
          ENDIF.
        WHEN `CCAU`.
          IF has_real_code( ls_include-lines ) = abap_true.
            ls_source-kind = `TESTCLASSES`.
            ls_source-name = `Test classes`.
            ls_source-filename = |{ lv_base }.clas.testclasses.abap|.
            APPEND ls_source TO lt_others.
          ENDIF.
        WHEN `CCMAC`.
          IF has_real_code( ls_include-lines ) = abap_true.
            ls_source-kind = `MACROS`.
            ls_source-name = `Macros`.
            ls_source-filename = |{ lv_base }.clas.macros.abap|.
            APPEND ls_source TO lt_others.
          ENDIF.
        WHEN OTHERS.
          IF lv_suffix CP 'CM*' OR ls_include-method IS NOT INITIAL.
            APPEND ls_include TO lt_methods.
          ELSE.
            ls_source-kind = `INCLUDE`.
            ls_source-name = ls_include-name.
            APPEND ls_source TO lt_others.
          ENDIF.
      ENDCASE.
    ENDLOOP.

    SORT lt_methods BY name.

    IF lv_has_cu = abap_true.
      " complete source: CU, CO, CI, ENDCLASS, implementation with methods
      APPEND LINES OF lt_cu TO lt_definition.
      APPEND `` TO lt_definition.
      APPEND LINES OF lt_co TO lt_definition.
      APPEND `` TO lt_definition.
      APPEND LINES OF lt_ci TO lt_definition.
      APPEND `ENDCLASS.` TO lt_definition.

      lt_full = lt_definition.
      APPEND `` TO lt_full.
      APPEND `` TO lt_full.
      APPEND |CLASS { to_lower( is_object-obj_name ) } IMPLEMENTATION.| TO lt_full.
      LOOP AT lt_methods INTO ls_include.
        APPEND `` TO lt_full.
        APPEND LINES OF ls_include-lines TO lt_full.
      ENDLOOP.
      APPEND `ENDCLASS.` TO lt_full.

      CLEAR ls_source.
      ls_source-kind = `FULL`.
      ls_source-name = `Complete source`.
      ls_source-lines = lt_full.
      ls_source-filename = |{ lv_base }.clas.abap|.
      APPEND ls_source TO rt_sources.

      CLEAR ls_source.
      ls_source-kind = `DEFINITION`.
      ls_source-name = `Definition`.
      ls_source-lines = lt_definition.
      APPEND ls_source TO rt_sources.
    ELSE.
      " partial transport (e.g. LIMU METH): includes one by one
      IF lt_co IS NOT INITIAL.
        APPEND VALUE #( kind = `INCLUDE` name = `Protected section` include = |{ lv_prefix }CO| lines = lt_co ) TO rt_sources.
      ENDIF.
      IF lt_ci IS NOT INITIAL.
        APPEND VALUE #( kind = `INCLUDE` name = `Private section` include = |{ lv_prefix }CI| lines = lt_ci ) TO rt_sources.
      ENDIF.
    ENDIF.

    LOOP AT lt_methods INTO ls_include.
      CLEAR ls_source.
      ls_source-kind = `METHOD`.
      ls_source-include = ls_include-name.
      IF ls_include-method IS NOT INITIAL.
        ls_source-name = ls_include-method.
      ELSE.
        ls_source-name = ls_include-name.
      ENDIF.
      ls_source-lines = ls_include-lines.
      APPEND ls_source TO rt_sources.
    ENDLOOP.

    APPEND LINES OF lt_others TO rt_sources.
  ENDMETHOD.


  METHOD function_sources.
    DATA lt_rows TYPE zif_trqv_types=>ty_rows.
    DATA ls_include TYPE ty_include.
    DATA ls_source TYPE zif_trqv_types=>ty_source.
    DATA lv_pname TYPE string.
    DATA lv_include TYPE string.
    DATA lv_base TYPE string.
    DATA lt_fm_includes TYPE string_table.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.

    lv_base = abapgit_name( is_object-obj_name ).

    " function modules from TFDIR: include = PNAME with SAPL -> L, then U + INCLUDE
    lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `TFDIR` ).
    LOOP AT lt_rows ASSIGNING <ls_row>.
      lv_pname = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `PNAME` ).
      REPLACE FIRST OCCURRENCE OF `SAPL` IN lv_pname WITH `L`.
      lv_include = |{ lv_pname }U{ zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `INCLUDE` ) }|.
      READ TABLE it_includes INTO ls_include WITH KEY name = lv_include.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      CLEAR ls_source.
      ls_source-kind = `FUNCTION`.
      ls_source-name = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `FUNCNAME` ).
      ls_source-include = lv_include.
      ls_source-lines = ls_include-lines.
      ls_source-filename = |{ lv_base }.fugr.{ abapgit_name( ls_source-name ) }.abap|.
      APPEND ls_source TO rt_sources.
      APPEND lv_include TO lt_fm_includes.
    ENDLOOP.

    " all includes of the group
    LOOP AT it_includes INTO ls_include.
      CLEAR ls_source.
      ls_source-kind = `INCLUDE`.
      ls_source-name = ls_include-name.
      ls_source-include = ls_include-name.
      ls_source-lines = ls_include-lines.
      READ TABLE lt_fm_includes WITH KEY table_line = ls_include-name TRANSPORTING NO FIELDS.
      IF sy-subrc <> 0.
        ls_source-filename = |{ lv_base }.fugr.{ abapgit_name( ls_include-name ) }.abap|.
      ENDIF.
      APPEND ls_source TO rt_sources.
    ENDLOOP.
  ENDMETHOD.


  METHOD cds_source.
    DATA lt_rows TYPE zif_trqv_types=>ty_rows.
    DATA lv_source TYPE string.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.

    lt_rows = rows_of( it_sections = is_object-sections iv_tabname = `DDDDLSRC` ).
    LOOP AT lt_rows ASSIGNING <ls_row>.
      lv_source = zcl_trqv_parser=>get_value( it_values = <ls_row>-values iv_name = `SOURCE` ).
      IF lv_source IS NOT INITIAL.
        EXIT.
      ENDIF.
    ENDLOOP.
    IF lv_source IS INITIAL.
      RETURN.
    ENDIF.
    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf IN lv_source WITH cl_abap_char_utilities=>newline.
    SPLIT lv_source AT cl_abap_char_utilities=>newline INTO TABLE rt_lines.
  ENDMETHOD.


  METHOD abapgit_name.
    rv_name = to_lower( iv_name ).
    REPLACE ALL OCCURRENCES OF '/' IN rv_name WITH '#'.
  ENDMETHOD.


  METHOD to_int.
    DATA lv_text TYPE string.

    lv_text = condense( iv_text ).
    IF lv_text IS INITIAL OR lv_text CN '0123456789-'.
      RETURN.
    ENDIF.
    TRY.
        rv_value = lv_text.
      CATCH cx_sy_conversion_error.
        rv_value = 0.
    ENDTRY.
  ENDMETHOD.


  METHOD pad_right.
    DATA lv_len TYPE i.

    rv_text = iv_text.
    lv_len = strlen( rv_text ).
    IF lv_len < iv_length.
      rv_text = rv_text && repeat( val = ` ` occ = iv_length - lv_len ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.

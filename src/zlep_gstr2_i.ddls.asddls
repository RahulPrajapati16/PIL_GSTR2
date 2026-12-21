@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2 Item View'
@Metadata.ignorePropagatedAnnotations: true
define view entity zlep_gstr2_i
  as select distinct from I_OperationalAcctgDocItem as A

  /*----------------------------------------------------------*/
  /* TAX BASE AMOUNT                                          */
  /*----------------------------------------------------------*/

    left outer join       ZZGSTR_BASE_AMT           as BA   on  BA.AccountingDocument     = A.AccountingDocument
                                                            and BA.FiscalYear             = A.FiscalYear
                                                            and BA.CompanyCode            = A.CompanyCode
                                                            and BA.TaxCode                = A.TaxCode
                                                            and BA.TaxItemGroup           = A.TaxItemGroup
                                                            and BA.TaxItemAcctgDocItemRef = A.TaxItemAcctgDocItemRef


  /*----------------------------------------------------------*/
  /* CGST                                                     */
  /*----------------------------------------------------------*/

    left outer join       I_OperationalAcctgDocItem as CG   on  CG.AccountingDocument           = A.AccountingDocument
                                                            and CG.FiscalYear                   = A.FiscalYear
                                                            and CG.CompanyCode                  = A.CompanyCode
                                                            and CG.TaxItemGroup                 = A.TaxItemGroup
                                                            and CG.AccountingDocumentItemType   = 'T'
                                                            and CG.TransactionTypeDetermination = 'JIC'


  /*----------------------------------------------------------*/
  /* SGST                                                     */
  /*----------------------------------------------------------*/

    left outer join       I_OperationalAcctgDocItem as SG   on  SG.AccountingDocument           = A.AccountingDocument
                                                            and SG.FiscalYear                   = A.FiscalYear
                                                            and SG.CompanyCode                  = A.CompanyCode
                                                            and SG.TaxItemGroup                 = A.TaxItemGroup
                                                            and SG.AccountingDocumentItemType   = 'T'
                                                            and SG.TransactionTypeDetermination = 'JIS'


  /*----------------------------------------------------------*/
  /* IGST                                                     */
  /*----------------------------------------------------------*/

    left outer join       I_OperationalAcctgDocItem as IG   on  IG.AccountingDocument           = A.AccountingDocument
                                                            and IG.FiscalYear                   = A.FiscalYear
                                                            and IG.CompanyCode                  = A.CompanyCode
                                                            and IG.TaxItemGroup                 = A.TaxItemGroup
                                                            and IG.AccountingDocumentItemType   = 'T'
                                                            and IG.TransactionTypeDetermination = 'JII'


  /*----------------------------------------------------------*/
  /* UGST                                                     */
  /*----------------------------------------------------------*/

    left outer join       I_OperationalAcctgDocItem as UG   on  UG.AccountingDocument           = A.AccountingDocument
                                                            and UG.FiscalYear                   = A.FiscalYear
                                                            and UG.CompanyCode                  = A.CompanyCode
                                                            and UG.TaxItemGroup                 = A.TaxItemGroup
                                                            and UG.AccountingDocumentItemType   = 'T'
                                                            and UG.TransactionTypeDetermination = 'JIU'

    left outer join       I_TaxCodeRate             as CPER on  CPER.TaxCode                 = A.TaxCode
                                                            and CPER.VATConditionType        = 'JICG'
                                                            and CPER.TaxCalculationProcedure = '0TXIN'

    left outer join       I_TaxCodeRate             as SPER on  SPER.TaxCode                 = A.TaxCode
                                                            and SPER.VATConditionType        = 'JISG'
                                                            and SPER.TaxCalculationProcedure = '0TXIN'

    left outer join       I_TaxCodeRate             as IPER on  IPER.TaxCode                 = A.TaxCode
                                                            and IPER.VATConditionType        = 'JIIG'
                                                            and IPER.TaxCalculationProcedure = '0TXIN'

    left outer join       I_TaxCodeRate             as UPER on  UPER.TaxCode                 = A.TaxCode
                                                            and UPER.VATConditionType        = 'JIUG'
                                                            and UPER.TaxCalculationProcedure = '0TXIN'

  ///////////////////////////////////////////// 07/12/2026 ////////////////////////////////////////////////
    left outer join       I_GLAccountTextRawData    as GL   on  GL.GLAccount = A.GLAccount
                                                            and GL.Language  = 'E'

    left outer join       zlep_i_uom_map            as UMAP on UMAP.SapUom = A.BaseUnit
  ////////////////////////////////////////////////////////////////////////////////////////////
  association to parent zlep_gstr2_h as _PARENT on  $projection.CompanyCode        = _PARENT.CompanyCode
                                                and $projection.FiscalYear         = _PARENT.FiscalYear
                                                and $projection.AccountingDocument = _PARENT.AccountingDocument

{
      /*----------------------------------------------------------*/
      /* KEY                                                        */
      /*----------------------------------------------------------*/

  key A.CompanyCode,
  key A.FiscalYear,
  key A.AccountingDocument,
  key A.AccountingDocumentItem,

      A.GLAccount,
      GL.GLAccountName                       as ItemDescription,

      //      cast( 'N' as abap.char(1) )            as Service,

      case
        when substring(A.IN_HSNOrSACCode,1,2) = '99'
          then cast( 'Y' as abap.char(1) )
        else cast( 'N' as abap.char(1) ) end as Service,

      A.IN_HSNOrSACCode                      as HSNCode,
      A.Product                              as Barcode,

      cast( A.Quantity as abap.dec(13,3) )   as Quantity,

      //      A.BaseUnit                           as UQC,
      case
        when A.IN_HSNOrSACCode like '99%' then 'OTH'
        when UMAP.GstUom is not null then UMAP.GstUom
        else 'OTH'
      end                                    as UQC,

      /*----------------------------------------------------------*/
      /* DOCUMENT                                                  */
      /*----------------------------------------------------------*/

      A.PostingDate,
      A.TaxDeterminationDate,
      A.TaxCode,
      A.TaxItemGroup,
      A.TaxItemAcctgDocItemRef,

      /*----------------------------------------------------------*/
      /* ORGANIZATIONAL                                            */
      /*----------------------------------------------------------*/

      A.ProfitCenter,
      A.BusinessPlace,
      A.Segment,
      A.Plant,

      /*----------------------------------------------------------*/
      /* PURCHASE                                                  */
      /*----------------------------------------------------------*/

      A.PurchasingDocument,
      A.PurchasingDocumentItem,

      /*----------------------------------------------------------*/
      /* MATERIAL                                                  */
      /*----------------------------------------------------------*/

      A.Material,

      A.IN_HSNOrSACCode,
      A.GoodsMovementEntryUnit,

      /*----------------------------------------------------------*/
      /* TAXABLE VALUE                                             */
      /*----------------------------------------------------------*/

      case

          when A.TaxCode = 'IA'
            or A.TaxCode = 'IB'
            or A.TaxCode = 'IC'
            or A.TaxCode = 'ID'
            or A.TaxCode = 'IE'
            or A.TaxCode = 'IF'
            or A.TaxCode = 'IG'
            or A.TaxCode = 'IH'
            or A.TaxCode = 'II'

          then BA.TAX_BASE_AMOUNT1

          else BA.TAX_BASE_AMOUNT_1

      end                                    as TaxableValue,

      /*----------------------------------------------------------*/
      /* CGST                                                     */
      /*----------------------------------------------------------*/

      cast(
          case
              when CG.AccountingDocument is not null
              then cast( CG.AmountInCompanyCodeCurrency as abap.dec(15,2) )
              else 0
          end
          as abap.dec(16,3)
      )                                      as CGSTAmount,

      /*----------------------------------------------------------*/
      /* SGST                                                     */
      /*----------------------------------------------------------*/

      cast(
          case
              when SG.AccountingDocument is not null
              then cast( SG.AmountInCompanyCodeCurrency as abap.dec(15,2) )
              else 0
          end
          as abap.dec(16,3)
      )                                      as SGSTAmount,

      /*----------------------------------------------------------*/
      /* IGST                                                     */
      /*----------------------------------------------------------*/

      cast(
          case
              when IG.AccountingDocument is not null
              then cast( IG.AmountInCompanyCodeCurrency as abap.dec(15,2) )
              else 0
          end
          as abap.dec(16,3)
      )                                      as IGSTAmount,

      /*----------------------------------------------------------*/
      /* UGST                                                     */
      /*----------------------------------------------------------*/

      cast(
          case
              when UG.AccountingDocument is not null
              then cast( UG.AmountInCompanyCodeCurrency as abap.dec(15,2) )
              else 0
          end
          as abap.dec(16,3)
      )                                      as UGSTAmount,

      CPER.ConditionRateRatio                as CGST_PER,
      SPER.ConditionRateRatio                as SGST_PER,
      IPER.ConditionRateRatio                as IGST_PER,
      UPER.ConditionRateRatio                as UGST_PER,

      _PARENT

}
//where
//
//      A.AccountingDocumentItemType <> 'T'
//
//  and A.TaxCode                    <> ''
//
//  and A.TaxDeterminationDate       is not initial
//
//  and A.TaxItemAcctgDocItemRef     <> '000000'
//
//  and A.TaxItemGroup               <> '000';

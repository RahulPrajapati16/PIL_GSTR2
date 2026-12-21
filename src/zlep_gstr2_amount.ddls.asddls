@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2 Amount Calculation'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZLEP_GSTR2_AMOUNT
  as select from    I_OperationalAcctgDocItem as OADI

    left outer join I_TaxCodeRate             as CRate on  CRate.TaxCode                 = OADI.TaxCode
                                                       and CRate.VATConditionType        = 'JICG'
                                                       and CRate.TaxCalculationProcedure = '0TXIN'

    left outer join I_TaxCodeRate             as SRate on  SRate.TaxCode                 = OADI.TaxCode
                                                       and SRate.VATConditionType        = 'JISG'
                                                       and SRate.TaxCalculationProcedure = '0TXIN'

    left outer join I_TaxCodeRate             as IRate on  IRate.TaxCode                 = OADI.TaxCode
                                                       and IRate.VATConditionType        = 'JIIG'
                                                       and IRate.TaxCalculationProcedure = '0TXIN'

    left outer join I_TaxCodeRate             as URate on  URate.TaxCode                 = OADI.TaxCode
                                                       and URate.VATConditionType        = 'JIUG'
                                                       and URate.TaxCalculationProcedure = '0TXIN'

    left outer join I_OperationalAcctgDocItem as BASE  on  BASE.AccountingDocument             =  OADI.AccountingDocument
                                                       and BASE.CompanyCode                    =  OADI.CompanyCode
                                                       and BASE.FiscalYear                     =  OADI.FiscalYear
                                                       and BASE.TaxItemGroup                   =  OADI.TaxItemGroup
                                                       and BASE.TaxItemAcctgDocItemRef         =  OADI.TaxItemAcctgDocItemRef
                                                       and BASE.AccountingDocumentItemType     <> 'T'
                                                       and BASE.TaxCode                        <> ''
                                                       and BASE.TaxDeterminationDate           is not initial
                                                       and BASE.TaxItemAcctgDocItemRef         <> '000000'
                                                       and (
                                                          BASE.TransactionTypeDetermination    =  'WRX'
                                                          or BASE.TransactionTypeDetermination =  ''
                                                          or BASE.TransactionTypeDetermination =  'BSX'
                                                          or BASE.TransactionTypeDetermination =  'FR1'
                                                          or BASE.TransactionTypeDetermination =  'KBS'
                                                          or BASE.TransactionTypeDetermination =  'ANL'
                                                        )

{
  key OADI.CompanyCode,
  key OADI.FiscalYear,
  key OADI.AccountingDocument,

      /*======================================================*/
      /* CGST AMOUNT                                           */
      /*======================================================*/

      sum(
           case
             when OADI.TransactionTypeDetermination = 'JIC'
               then cast(
                          OADI.AmountInCompanyCodeCurrency as abap.dec(15,2)
                        )
             else cast( 0 as abap.dec(15,2) )
           end
      )    as CGSTAmount,

      /*======================================================*/
      /* SGST AMOUNT                                           */
      /*======================================================*/

      sum(
           case
             when OADI.TransactionTypeDetermination = 'JIC'
               then cast(
                          OADI.AmountInCompanyCodeCurrency as abap.dec(15,2)
                        )
             else cast( 0 as abap.dec(15,2) )
           end
         ) as SGSTAmount,

      /*======================================================*/
      /* IGST AMOUNT                                           */
      /*======================================================*/

      sum(
           case
             when OADI.TransactionTypeDetermination = 'JII'
               then cast(
                          OADI.AmountInCompanyCodeCurrency as abap.dec(15,2)
                        )
             else cast( 0 as abap.dec(15,2) )
           end
      )    as IGSTAmount,

      /*======================================================*/
      /* UGST AMOUNT                                           */
      /*======================================================*/

      sum(
           case
             when OADI.TransactionTypeDetermination = 'JIU'
               then cast(
                          OADI.AmountInCompanyCodeCurrency as abap.dec(15,2)
                        )
             else cast( 0 as abap.dec(15,2) )
           end
      )    as UGSTAmount,

      /*======================================================*/
      /* CGST RATE                                             */
      /*======================================================*/

      max(
           cast( CRate.ConditionRateRatio as abap.dec(15,2) )
         ) as CGST_Rate,

      /*======================================================*/
      /* SGST RATE                                             */
      /*======================================================*/

      max(
           cast( SRate.ConditionRateRatio as abap.dec(15,2) )
         ) as SGST_Rate,

      /*======================================================*/
      /* IGST RATE                                             */
      /*======================================================*/

      max(
           cast( IRate.ConditionRateRatio as abap.dec(15,2) )
         ) as IGST_Rate,

      /*======================================================*/
      /* UGST RATE                                             */
      /*======================================================*/

      max(
           cast( URate.ConditionRateRatio as abap.dec(15,2) )
         ) as UGST_Rate,

      /*======================================================*/
      /* TAXABLE BASE VALUE                */
      /*======================================================*/

      sum(
           case
             when OADI.TaxCode = 'IA' or OADI.TaxCode = 'IB' or OADI.TaxCode = 'IC' or OADI.TaxCode = 'ID'
               or OADI.TaxCode = 'IE' or OADI.TaxCode = 'IF' or OADI.TaxCode = 'IG' or OADI.TaxCode = 'IH'
               or OADI.TaxCode = 'II'
               then cast( BASE.OriginalTaxBaseAmount     as abap.dec(15,2) )
             else cast( BASE.AmountInCompanyCodeCurrency as abap.dec(15,2) )
           end
         ) as TaxableAmount,

      /*======================================================*/
      /* AMOUNT AFTER TAX (BASE + CGST + SGST + IGST + UGST)   */
      /*======================================================*/

      sum(
           case
             when OADI.TaxCode = 'IA' or OADI.TaxCode = 'IB' or OADI.TaxCode = 'IC' or OADI.TaxCode = 'ID'
               or OADI.TaxCode = 'IE' or OADI.TaxCode = 'IF' or OADI.TaxCode = 'IG' or OADI.TaxCode = 'IH'
               or OADI.TaxCode = 'II'
               then cast( BASE.OriginalTaxBaseAmount     as abap.dec(15,2) )
             else cast( BASE.AmountInCompanyCodeCurrency as abap.dec(15,2) )
           end
         )
      + sum(
           case
             when OADI.TransactionTypeDetermination = 'JIC'
               then cast( OADI.AmountInCompanyCodeCurrency as abap.dec(15,2) )
             else cast( 0 as abap.dec(15,2) )
           end
         )
      + sum(
           case
             when OADI.TransactionTypeDetermination = 'JIS'
               then cast( OADI.AmountInCompanyCodeCurrency as abap.dec(15,2) )
             else cast( 0 as abap.dec(15,2) )
           end
         )
      + sum(
           case
             when OADI.TransactionTypeDetermination = 'JII'
               then cast( OADI.AmountInCompanyCodeCurrency as abap.dec(15,2) )
             else cast( 0 as abap.dec(15,2) )
           end
         )
      + sum(
           case
             when OADI.TransactionTypeDetermination = 'JIU'
               then cast( OADI.AmountInCompanyCodeCurrency as abap.dec(15,2) )
             else cast( 0 as abap.dec(15,2) )
           end
         ) as TotalAmount

}
where
     OADI.GLAccount = '2051000010'
  or OADI.GLAccount = '2051000030'
  or OADI.GLAccount = '1051000030'
  or OADI.GLAccount = '1051000050'
group by
  OADI.CompanyCode,
  OADI.FiscalYear,
  OADI.AccountingDocument

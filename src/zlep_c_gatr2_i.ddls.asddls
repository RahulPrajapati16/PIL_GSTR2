@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2 Item Consumption View'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define view entity zlep_c_gatr2_i
  as projection on zlep_gstr2_i
{
  key CompanyCode,
  key FiscalYear,
  key AccountingDocument,
  key AccountingDocumentItem,
      GLAccount,
      PostingDate,
      TaxDeterminationDate,
      TaxCode,
      TaxItemGroup,
      TaxItemAcctgDocItemRef,
      ProfitCenter,
      BusinessPlace,
      Segment,
      Plant,
      PurchasingDocument,
      PurchasingDocumentItem,
      Material,
      Quantity,
      IN_HSNOrSACCode,
      GoodsMovementEntryUnit,
      TaxableValue,
      CGSTAmount,
      SGSTAmount,
      IGSTAmount,
      UGSTAmount,
      CGST_PER,
      SGST_PER,
      IGST_PER,
      UGST_PER,

      _PARENT : redirected to parent zlep_c_gstr2_h
}

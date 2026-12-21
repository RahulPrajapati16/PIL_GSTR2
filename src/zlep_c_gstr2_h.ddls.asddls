@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2 Header Consumption View'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define root view entity zlep_c_gstr2_h
  provider contract transactional_query
  as projection on zlep_gstr2_h
{
  key CompanyCode,
  key FiscalYear,
  key AccountingDocument,
      fp,
      rev_chrg,
      inv_typ,
      Supplier_ID,
      Supplier_Name,
      Supplier_Gstr,
      Supplier_Region,
      Supplier_RegionName,
      supplier_invoice,
      Receiver_plant,
      Receiver_AddID,
      Receiver_GSTIN,
      Receiver_Name,
      Receiver_FullName,
      Receiver_City,
      Receiver_PostalCode,
      Receiver_Country,
      Receiver_Region,
      Receiver_StreetName,
      sply_ty,
      AccountingDocumentType,
      PostingDate,
      DocumentDate,
      TaxDeterminationDate,
      //      TaxCode,
      //      Reference3IDByBusinessPartner,

      CGSTAmount,
      SGSTAmount,
      IGSTAmount,
      CGST_Rate,
      SGST_Rate,
      IGST_Rate,
      TaxableAmount,
      TotalAmount,

      IMS_Status,
      IMS_Remark,
      GstrA_Status,
      GstrA_Remark,
      GstrB_Status,
      GstrB_Remark,

      gst2error,
      Gstr2Status,

      _child : redirected to composition child zlep_c_gatr2_i
}

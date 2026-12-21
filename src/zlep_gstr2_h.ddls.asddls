@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2 Header Details'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zlep_gstr2_h
  as select distinct from I_JournalEntry              as JE

    left outer join       I_OperationalAcctgDocItem   as OAD      on  OAD.AccountingDocument = JE.AccountingDocument
                                                                  and OAD.FiscalYear         = JE.FiscalYear
                                                                  and OAD.CompanyCode        = JE.CompanyCode

    left outer join       zlep_gstr2_supplier         as SUPPLIER on  SUPPLIER.AccountingDocument = JE.AccountingDocument
                                                                  and SUPPLIER.FiscalYear         = JE.FiscalYear
                                                                  and SUPPLIER.CompanyCode        = JE.CompanyCode

    left outer join       I_Plant                     as PLANT    on PLANT.Plant = OAD.BusinessPlace

    left outer join       I_IN_BusinessPlaceTaxDetail as BP       on  BP.BusinessPlace = OAD.BusinessPlace
                                                                  and BP.CompanyCode   = OAD.CompanyCode

    left outer join       I_Address_2                 as ADD      on ADD.AddressID = PLANT.AddressID

    left outer join       ZLEP_GSTR2_AMOUNT           as AMT      on  AMT.CompanyCode        = JE.CompanyCode
                                                                  and AMT.FiscalYear         = JE.FiscalYear
                                                                  and AMT.AccountingDocument = JE.AccountingDocument

    left outer join       zlep_i_ims2                 as ims      on  ims.Inum  = JE.DocumentReferenceID
                                                                  and ims.Gstin = BP.IN_GSTIdentificationNumber
                                                                  and ims.Stin  = SUPPLIER.TaxNumber3

    left outer join       zlep_i_gstr2a_h             as GSTRA    on  GSTRA.Inum       = JE.DocumentReferenceID
                                                                  and GSTRA.PlantGstin = BP.IN_GSTIdentificationNumber
                                                                  and GSTRA.SuppGstin  = SUPPLIER.TaxNumber3

    left outer join       zlep_i_gstr2a_h             as GSTRB    on  GSTRB.Inum       = JE.DocumentReferenceID
                                                                  and GSTRB.PlantGstin = BP.IN_GSTIdentificationNumber
                                                                  and GSTRB.SuppGstin  = SUPPLIER.TaxNumber3

    left outer join       ZLEP_I_GSTR2_RESP           as gst2resp on  gst2resp.Companycode        = JE.CompanyCode
                                                                  and gst2resp.Fiscalyear         = JE.FiscalYear
                                                                  and gst2resp.Accountingdocument = JE.AccountingDocument


  composition [0..*] of zlep_gstr2_i as _child

{
  key JE.CompanyCode,
  key JE.FiscalYear,
  key JE.AccountingDocument,
      JE.AccountingDocumentType,
      JE.ReferenceDocumentType,
      JE.PostingDate,
      JE.DocumentDate,

      concat(
              substring(JE.PostingDate,5,2),
              substring(JE.PostingDate,1,4)
            )                       as fp,

      //      case
      //        when OAD.TaxCode = 'R1'
      //          or OAD.TaxCode = 'R2'
      //          or OAD.TaxCode = 'R5'
      //          or OAD.TaxCode = 'R6'
      //          or OAD.TaxCode = 'R7'
      //          or OAD.TaxCode = 'R8'
      //            then cast('Y' as abap.char(1))
      //        else cast('N' as abap.char(1))
      //      end                           as rev_chrg,

      case
        when OAD.TaxCode = 'R1'
          or OAD.TaxCode = 'R2'
          or OAD.TaxCode = 'R5'
          or OAD.TaxCode = 'R6'
          or OAD.TaxCode = 'R7'
          or OAD.TaxCode = 'R8'
        then cast('Y' as abap.char(1))
        else cast('N' as abap.char(1))
      end                           as rev_chrg,

      cast('R' as abap.char(1))     as inv_typ,

      /* Supplier Details */
      SUPPLIER.Supplier             as Supplier_ID,
      SUPPLIER.SupplierName         as Supplier_Name,
      SUPPLIER.TaxNumber3           as Supplier_Gstr,
      SUPPLIER.Region               as Supplier_Region,
      SUPPLIER.RegionName           as Supplier_RegionName,
      JE.DocumentReferenceID        as supplier_invoice,

      /* Receiving Details */
      OAD.BusinessPlace             as Receiver_plant,
      ADD.AddressID                 as Receiver_AddID,
      BP.IN_GSTIdentificationNumber as Receiver_GSTIN,
      ADD.OrganizationName1         as Receiver_Name,
      ADD.OrganizationName1         as Receiver_FullName,
      ADD.CityName                  as Receiver_City,
      ADD.PostalCode                as Receiver_PostalCode,
      ADD.Country                   as Receiver_Country,
      ADD.Region                    as Receiver_Region,
      ADD.StreetName                as Receiver_StreetName,

      case
        when SUPPLIER.Region = ADD.Region
          then cast('INTRA' as abap.char(5))
        else cast('INTER' as abap.char(5))
      end                           as sply_ty,

      case
        when JE.AccountingDocumentType = 'KG'
          or AMT.TotalAmount < 0
          then case
                 when SUPPLIER.TaxNumber3 is not null
                  and SUPPLIER.TaxNumber3 <> ''
                  and SUPPLIER.TaxNumber3 <> 'URP'
                  and SUPPLIER.TaxNumber3 <> 'NA'
                   then cast('CDN' as abap.char(5))
                 else cast('CDNUR' as abap.char(5))
               end
        else case
               when SUPPLIER.TaxNumber3 is not null
                and SUPPLIER.TaxNumber3 <> ''
                and SUPPLIER.TaxNumber3 <> 'URP'
                and SUPPLIER.TaxNumber3 <> 'NA'
                 then cast('B2B' as abap.char(5))
               else cast('B2BUR' as abap.char(5))
             end
      end                           as type,

      OAD.TaxDeterminationDate,
      //      OAD.Reference3IDByBusinessPartner,

      AMT.CGSTAmount,
      AMT.SGSTAmount,
      AMT.IGSTAmount,
      AMT.CGST_Rate,
      AMT.SGST_Rate,
      AMT.IGST_Rate,
      AMT.TaxableAmount,
      AMT.TotalAmount,

      case
        when ims.Inum <> ''
          then cast('S' as abap.char(1))
        else
          cast('P' as abap.char(1))
      end                           as IMS_Status,

      cast('' as abap.char(1))      as IMS_Remark,

      case
        when GSTRA.Inum <> ''
          then cast('S' as abap.char(1))
        else
          cast('P' as abap.char(1))
      end                           as GstrA_Status,

      cast('' as abap.char(1))      as GstrA_Remark,

      case
        when GSTRB.Inum <> ''
          then cast('S' as abap.char(1))
        else
          cast('P' as abap.char(1))
      end                           as GstrB_Status,

      cast('' as abap.char(1))      as GstrB_Remark,

      gst2resp.Errormessage         as gst2error,
      gst2resp.Gstr2Status          as Gstr2Status,

      _child

}

where

     OAD.GLAccount = '2051000010'
  or OAD.GLAccount = '2051000030'
  or OAD.GLAccount = '1051000030'
  or OAD.GLAccount = '1051000050'

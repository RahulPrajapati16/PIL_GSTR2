@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2A Header Interface View'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zlep_i_gstr2a_h
  as select from zlep_gstr2a_h
{
  key inv_no            as InvNo,
  key plant_gstin       as PlantGstin,
  key supp_gstin        as SuppGstin,
      inv_catagory      as InvCatagory,
      supp_name         as SuppName,
      filing_period     as FilingPeriod,
      cfs3b             as Cfs3b,
      filing_date       as FilingDate,
      reverse_chrg      as ReverseChrg,
      inv_data          as InvData,
      plant_region      as PlantRegion,
      source_type       as SourceType,
      igst_amt          as IgstAmt,
      cgst_amt          as CgstAmt,
      sgst_amt          as SgstAmt,
      cess_amt          as CessAmt,
      taxable_amt       as TaxableAmt,
      inv_amt           as InvAmt,
      inv_typ           as InvTyp,
      cfs               as Cfs,
      gstr2a_fetch_date as Gstr2aFetchDate,
      source            as Source,
      inum              as Inum,
      reason            as Reason,
      irngendate        as Irngendate,
      filiing_prd       as FiliingPrd,
      sections          as Sections,
      cancel_date       as CancelDate,
      atyp              as Atyp,
      irn               as Irn,
      itcavl            as Itcavl,
      inv_val           as InvVal,
      status            as Status
}

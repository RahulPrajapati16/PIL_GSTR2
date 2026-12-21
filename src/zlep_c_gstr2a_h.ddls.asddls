@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2A Header Consumption View'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zlep_c_gstr2a_h
  provider contract transactional_query
  as projection on zlep_i_gstr2a_h
{
  key InvNo,
  key PlantGstin,
  key SuppGstin,
      InvCatagory,
      SuppName,
      FilingPeriod,
      Cfs3b,
      FilingDate,
      ReverseChrg,
      InvData,
      PlantRegion,
      SourceType,
      IgstAmt,
      CgstAmt,
      SgstAmt,
      CessAmt,
      TaxableAmt,
      InvAmt,
      InvTyp,
      Cfs,
      Gstr2aFetchDate,
      Source,
      Inum,
      Reason,
      Irngendate,
      FiliingPrd,
      Sections,
      CancelDate,
      Atyp,
      Irn,
      Itcavl,
      InvVal,
      Status
}

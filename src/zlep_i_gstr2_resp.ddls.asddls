@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2 Response Table'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZLEP_I_GSTR2_RESP
  as select from zlep_gstr2_resp
  //  composition of target_data_source_name as _association_name
{
  key companycode        as Companycode,
  key fiscalyear         as Fiscalyear,
  key accountingdocument as Accountingdocument,
      gstr2_status       as Gstr2Status,
      filetxnid          as Filetxnid,
      statuscode         as Statuscode,
      errormessage       as Errormessage
      //      _association_name // Make association public
}

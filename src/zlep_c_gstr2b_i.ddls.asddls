@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2B Item Consumption View'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zlep_c_gstr2b_i
  provider contract transactional_query
  as projection on zlep_i_gstr2b_i
{
  key Inum,
  key ItemNum,
      Samt,
      Csamt,
      Txval,
      Irt,
      Camt,
      Iamt
}

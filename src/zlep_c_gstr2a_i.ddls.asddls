@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2A Item Consumption View'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zlep_c_gstr2a_i
  provider contract transactional_query
  as projection on zlep_i_gstr2a_i
{
  key InvNo,
  key InvItemNo,
      Samt,
      Camt,
      Iamt,
      Csamt,
      Srt,
      Crt,
      Irt,
      Txval
}

@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2A Item Interface View'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zlep_i_gstr2a_i
  as select from zlep_gstr2a_i
{
  key inv_no      as InvNo,
  key inv_item_no as InvItemNo,
      samt        as Samt,
      camt        as Camt,
      iamt        as Iamt,
      csamt       as Csamt,
      srt         as Srt,
      crt         as Crt,
      irt         as Irt,
      txval       as Txval
}

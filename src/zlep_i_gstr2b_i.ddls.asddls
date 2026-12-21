@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GSTR2B Item Interface View'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zlep_i_gstr2b_i
  as select from zlep_gstr2b_i
{
  key inum     as Inum,
  key item_num as ItemNum,
      samt     as Samt,
      csamt    as Csamt,
      txval    as Txval,
      irt      as Irt,
      camt     as Camt,
      iamt     as Iamt
}

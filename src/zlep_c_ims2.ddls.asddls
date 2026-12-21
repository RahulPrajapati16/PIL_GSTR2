@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Consumption View For IMS2'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zlep_c_ims2
  provider contract transactional_query
  as projection on zlep_i_ims2
{
  key Inum,
  key Gstin,
  key Stin,
      Val,
      Samt,
      Txval,
      Isection,
      Camt,
      Iamt,
      InvTyp,
      Supfilingdt,
      Pos,
      Idt,
      Action,
      Supfilingpref
}

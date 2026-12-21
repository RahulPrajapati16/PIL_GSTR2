@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'CDS View For IMS2'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zlep_i_ims2
  as select from zlep_tbl_ims2
{
  key inum          as Inum,
  key gstin         as Gstin,
  key stin          as Stin,
      val           as Val,
      samt          as Samt,
      txval         as Txval,
      isection      as Isection,
      camt          as Camt,
      iamt          as Iamt,
      inv_typ       as InvTyp,
      supfilingdt   as Supfilingdt,
      pos           as Pos,
      idt           as Idt,
      action        as Action,
      supfilingpref as Supfilingpref
}

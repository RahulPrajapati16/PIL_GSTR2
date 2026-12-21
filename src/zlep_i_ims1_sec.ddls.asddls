@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'View For IMS1 Section'
@Metadata.ignorePropagatedAnnotations: true
define view entity zlep_i_ims1_sec
  as select from DDCDS_CUSTOMER_DOMAIN_VALUE( p_domain_name: 'ZLEP_IMS_SEC' )
{
  key domain_name,
  key value_position,
      value_low,
      value_high
}

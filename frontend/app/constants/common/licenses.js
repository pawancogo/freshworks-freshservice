const BUSINESS_FULLTIME = { 
  id: 'business_fulltime', 
  name: 'business_agent', 
  display_name: 'fs.applications.detail.license.business_fulltime', 
  occasional: false,
  typeText: 'seat'
};

const IT_FULLTIME = { 
  id: 'it_fulltime', 
  name: 'it_agent', 
  display_name: 'fs.applications.detail.license.it_fulltime',
  display_name_unless_biz_addon: 'fs.applications.detail.license.fulltime_agent',
  occasional: false,
  typeText: 'seat'
};

const IT_OCCASIONAL = { 
  id: 'it_occasional', 
  name: 'it_agent', 
  display_name: 'fs.applications.detail.license.it_occasional',
  display_name_unless_biz_addon: 'fs.applications.detail.license.occasional_agent',
  occasional: true,
  typeText: 'daypass'
};

export {
  BUSINESS_FULLTIME,
  IT_FULLTIME,
  IT_OCCASIONAL
}
/******************************************************************************************************************************************/
/* This is the main JS file to load the SAM list. File uses React.createClass and React.createElement to 
/* avoid ES6 and JSX compilation issues.
/* JS Dependencies : itil/SAM/react.min.js, itil/SAM/react-dom.min.js, itil/SAM/react-bootstrap-table.min.js,itil/SAM/axios.min.js
/* React Version : 15.1.0
/* Link to React-Bootstrap-Table : https://allenfang.github.io/react-bootstrap-table/
/* 
/******************************************************************************************************************************************/
//Variable declarations
var createReactElement,createReactClass,globals,appId,sam_fetch_call,cancel,response_license_obj,software_contract_type_id;
createReactElement = React.createElement;
createReactClass = React.createClass;
axios.defaults.headers.common = {
    "X-Requested-With": "XMLHttpRequest",
    "X-CSRF-TOKEN" : document.querySelector("meta[name='csrf-token']").getAttribute("content")
};

//Do not change the keys below with other existing/newly_added keys from other trees, other than *.cmdb.applications.* (Has been added to i18n-js.yml)
var translationProps = {
  export : I18n.t("cmdb.applications.list.export"),
  export_success : I18n.t("cmdb.applications.list.export_success"),
  export_error : I18n.t("cmdb.applications.list.SAM_list_ajax_error"),
  product_Id : I18n.t("cmdb.applications.list.product_Id"),
  software : I18n.t("cmdb.applications.list.software"),
  status : I18n.t("cmdb.applications.list.status"),
  software_category : I18n.t("cmdb.applications.list.software_category"),
  installation_count : I18n.t("cmdb.applications.list.installation_count"),
  no_data_in_view : I18n.t("cmdb.applications.list.no_data_in_view"),
  showing_of : I18n.t("cmdb.applications.list.showing_of"),
  searchPlaceholder : I18n.t("cmdb.applications.list.searchPlaceholder"),
  software_update_placeholder : I18n.t("cmdb.applications.list.software_update_placeholder"),
  update_title : I18n.t("cmdb.applications.list.update_title"),
  assign : I18n.t("cmdb.applications.list.assign"),
  assigning : I18n.t("cmdb.applications.list.assigning"),
  cancel : I18n.t("cmdb.applications.list.cancel"),
  add_and_assign : I18n.t("cmdb.applications.list.add_and_assign"),
  update_success : I18n.t("cmdb.applications.list.update_success"),
  update_software : I18n.t("cmdb.applications.list.update_software"),
  update_failure : I18n.t("cmdb.applications.list.update_failure"),
  please_try_later : I18n.t("cmdb.applications.list.please_try_later"),
  set_status : I18n.t("cmdb.applications.list.set_status"),
  assign_category : I18n.t("cmdb.applications.list.assign_category"),
  invalid_json : I18n.t("cmdb.applications.list.invalid_json"),
  feedback_title : I18n.t("cmdb.applications.feedback_form.title"),
  feedback_header : I18n.t("cmdb.applications.feedback_form.header"),
  feedback_placeholder : I18n.t("cmdb.applications.feedback_form.placeholder"),
  feedback_thanks : I18n.t("cmdb.applications.feedback_form.img_reply"),
  feedback_send : I18n.t("cmdb.applications.feedback_form.send"),
  feedback_reply_note_one : I18n.t("cmdb.applications.feedback_form.reply_note_one"),
  feedback_reply_note_two : I18n.t("cmdb.applications.feedback_form.reply_note_two"),
  statusMap : {
    1 : I18n.t("cmdb.applications.list.status_map.restricted"),
    2 : I18n.t("cmdb.applications.list.status_map.ignored"),
    3 : I18n.t("cmdb.applications.list.status_map.managed"),
    4 : I18n.t("cmdb.applications.list.status_map.discovered"),
    5 : I18n.t("cmdb.applications.list.status_map.disabled"),
    6 : I18n.t("cmdb.applications.list.status_map.in_review")
  },
  licenseComplianceMap : {
    0 : I18n.t("cmdb.applications.detail.visuals.unlicensed"),
    1 : I18n.t("cmdb.applications.detail.visuals.compliant"),
    2 : I18n.t("cmdb.applications.detail.visuals.non_compliant"),
    3 : I18n.t("cmdb.applications.detail.visuals.nearing_non_compliance")
  },
  applicationsFilterMap : {
    "all" : I18n.t("cmdb.applications.list.all_software"),
    "ignored" : I18n.t("cmdb.applications.list.status_map.ignored"),
    "managed" : I18n.t("cmdb.applications.list.status_map.managed"),
    "blacklisted" : I18n.t("cmdb.applications.list.status_map.blacklisted")
  },
  appname : I18n.t("cmdb.applications.detail.name"),
  publisher : I18n.t("cmdb.applications.list.manufacturer"),
  installations : I18n.t("cmdb.applications.detail.tabs.installations"),
  licenses : I18n.t("cmdb.applications.detail.tabs.licenses"),
  properties : I18n.t("cmdb.applications.detail.tabs.properties"),
  installation_id : I18n.t("cmdb.applications.detail.installation.installation_id"),
  installed_machine : I18n.t("cmdb.applications.detail.installation.installed_machine"),
  version : I18n.t("cmdb.applications.detail.installation.version"),
  user : I18n.t("cmdb.applications.detail.installation.user"),
  installation_date : I18n.t("cmdb.applications.detail.installation.installation_date"),
  no_installations_available : I18n.t("cmdb.applications.detail.installation.no_data_available"),
  license_id : I18n.t("cmdb.applications.detail.license.license_id"),
  contract_name : I18n.t("cmdb.applications.detail.license.contract_name"),
  no_of_licenses : I18n.t("cmdb.applications.detail.license.no_of_licenses"),
  license_type : I18n.t("cmdb.applications.detail.license.license_type"),
  expiry_date : I18n.t("cmdb.applications.detail.license.expiry_date"),
  created_date : I18n.t("cmdb.applications.detail.license.created_date"),
  no_licenses_available : I18n.t("cmdb.applications.detail.license.no_data_available"),
  contractStatusMap : {
    1: I18n.t("cmdb.applications.detail.license.table.draft"),
    2: I18n.t("cmdb.applications.detail.license.table.pending"),
    3: I18n.t("cmdb.applications.detail.license.table.approved"),
    4: I18n.t("cmdb.applications.detail.license.table.active"),
    5: I18n.t("cmdb.applications.detail.license.table.expired"),
    6: I18n.t("cmdb.applications.detail.license.table.rejected"),
    7: I18n.t("cmdb.applications.detail.license.table.cancelled"),
    8: I18n.t("cmdb.applications.detail.license.table.pending_esign"),
    9: I18n.t("cmdb.applications.detail.license.table.esigned"),
    10: I18n.t("cmdb.applications.detail.license.table.decline_esign"),
  },
  licenseTypeMap : {
    1: I18n.t("cmdb.applications.detail.license.table.open_source"),
    2: I18n.t("cmdb.applications.detail.license.table.commercial"),
    3: I18n.t("cmdb.applications.detail.license.table.volume"),
    4: I18n.t("cmdb.applications.detail.license.table.enterprise"),
    5: I18n.t("cmdb.applications.detail.license.table.free"),
    6: I18n.t("cmdb.applications.detail.license.table.trial")
  },
  software_list_no_data_available : I18n.t("cmdb.applications.software_list.no_data_available"),
  software_list_searchPlaceholder : I18n.t("cmdb.applications.software_list.searchPlaceholder"),
  take_a_tour : I18n.t("cmdb.applications.list.take_a_tour"),
  create_new_contract : I18n.t("cmdb.applications.detail.license.create_new_contract"),
  installs : I18n.t("cmdb.applications.detail.visuals.installs"),
  available : I18n.t("cmdb.applications.detail.visuals.available"),
  purchased : I18n.t("cmdb.applications.detail.visuals.purchased"),
  software_compliance : I18n.t("cmdb.applications.detail.visuals.software_compliance"),
  utilisation_overview : I18n.t("cmdb.applications.detail.visuals.utilisation_overview"),
  spend_overview : I18n.t("cmdb.applications.detail.visuals.spend_overview"),
  users : I18n.t("cmdb.applications.detail.visuals.users"),
  unlimited : I18n.t("cmdb.applications.detail.visuals.unlimited"),
  total_spend : I18n.t("cmdb.applications.detail.visuals.total_spend"),
  no_data_create_license : I18n.t("cmdb.applications.detail.visuals.no_data_create_license"),
  no_data_overview : I18n.t("cmdb.applications.detail.visuals.no_data_overview")
};

var CancelToken = axios.CancelToken;
var loaderSAM = createReactClass({
  render: function() {
    return (
      createReactElement("div",{id: "SAM_loader"+this.props.divId, className: "SAM_loader fs-animation fs-animation-small"})
    );
  }
});

var handleErrors = function(error,hideElements,showElements,showUnknownErrorElements){
  if(error.response && error.response.status == 403){
      jQuery("#SAM_page_loader").hide();
      jQuery(hideElements).hide();
      jQuery(showElements).show();
  }
  else if(error.response && error.response.status == 401){
    window.location.href = "/support/login";
  }
  else if(error.message != "Cancel previous call"){
    jQuery("#SAM_page_loader").hide();
    jQuery(hideElements).hide();
    jQuery(showUnknownErrorElements).show();
  }
};
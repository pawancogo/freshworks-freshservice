(function () {
  let checklistSectionValid = true;
  let checklistMappingProgrammaticSubmit = false;
  const api = {
    isChecklistSectionValid: function() { return checklistSectionValid; },
    setIsChecklistSectionValid: function(v) { checklistSectionValid = v; },
    isChecklistMappingProgrammaticSubmit: function() { return checklistMappingProgrammaticSubmit; },
    setIsChecklistMappingProgrammaticSubmit: function(v) { checklistMappingProgrammaticSubmit = v; }
  };
  // Freeze to prevent modification of methods
  window.catalogChecklist = Object.freeze(api);
})();

window.addEventListener('fs-react-mfe-on-message', function (event) {
  const detail = event && event.detail;
  const action = detail && detail.action;
  const requestData = detail && detail.payload;
  const mappingRequest = requestData && requestData.payload && requestData.payload.checklist_template_mappings;
  const cc = window.catalogChecklist;
  if (!cc) return;
  if (action === 'saveChecklistTemplateMappings') {
    if (requestData.isValid) {
      const requestPayload = mappingRequest ? JSON.stringify(mappingRequest) : '';
      jQuery('#checklist_template_mappings_input').val(requestPayload);
      cc.setIsChecklistSectionValid(true);
    } else {
      cc.setIsChecklistSectionValid(false);
    }
    cc.setIsChecklistMappingProgrammaticSubmit(true);
    jQuery('#catalogItem').submit();
  }
});

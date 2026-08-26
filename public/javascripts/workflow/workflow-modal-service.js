function WorkflowModalService(id, module, workflow_type){
  var workflow_id = id;
  var workflow_module = module;
  var workflow_type = workflow_type; 
  var moduleAutomatorHash = workflow_module + '_automator';
  var module_automator_path = workflow_module + '_automators';
  var workflow_name = jQuery('#sticky_header .workflow-header .title').text();
  var all_asset_id = "0";
  var task_parent_default_id = 1;
  var asset_type_select_values = [];
  var bulkRestoreMeta;

  function handleDuplicateNameError(res, modal, label) {
    modal.find('label.error[for="name"]').addClass('hide');
    if (res.item && res.item.deleted) {
      label.text(I18n.t('js_translations.wf_create_sidebar.name_exists_in_trash')).removeClass('hide');
    } else {
      label.text(I18n.t('js_translations.wf_create_sidebar.name_taken')).removeClass('hide');
    }
  }

  function workflowActions(res, modal){
    var label = modal.find('.workflow_name_error');
    var btn = modal.find('.has_name_check .btn-primary');
    var type = modal.find('form').attr('data-type');
    var title = modal.find('input');

    // name already exists
    if(res.status == true){
      if(type == 'edit'){   
        if(title.val() == title.attr('data-value')){
          updateNameAndDescription(modal);
        }else{
          handleDuplicateNameError(res, modal, label);
        }
      }else{
        handleDuplicateNameError(res, modal, label);
      }
    }else{
        label.addClass('hide');
        modal.find('.btn-primary').addClass('disabled');
        switch(type){
          case 'clone': cloneWorkflow(modal); break;
          case 'create': setTimeout(function(){ createWorkflow(modal,  modal.find('form').attr('data-module')) }, 200); break;
          case 'edit': updateNameAndDescription(modal); break;
        }
    }
  }

  function workspaceRoutePath(paths, workspace_id) {
    var routeData = (typeof(workflowPristineData) == 'undefined') ? wsDetails : workflowPristineData;
    var route_ws_id = workspace_id ? workspace_id : routeData.workspace_data.current;
    return ['ws', route_ws_id].concat(paths);
  }

  function updateWorkflowHeadersDOM(res, modal){
      //static text 
      var _name = res.item.name.trim();
      var _text = res.item.description.trim();
      var _select = res.item.additional_config.asset_type_id;
      var _copy_name = translate('copy_of').concat(_name);

      jQuery('.workflow-title').text(_name);
      var description = jQuery('.workflow-description span');
      var edit_trigger = jQuery('.trigger_edit_description');
      var clone_modal = jQuery('#clone_workflow_modal');
      var asset_type_text = jQuery('.workflow-asset-type .asset-type-value');

      var textarea = modal.find('textarea');
      var title = modal.find('input.text');
      var asset_type_select_edit = modal.find('#asset_type_id_for_edit');
      
      var clone_textarea = clone_modal.find('textarea');
      var clone_input = clone_modal.find('input.text');
      var asset_type_select_clone = clone_modal.find('#asset_type_id_for_clone');

      modal.find('.btn-primary').removeClass('disabled');
      title.val(_name);
      title.attr('data-value', _name);
      if(typeof _select !== 'undefined'){
        asset_type_select_edit.attr("data-asset-type-id",_select).val(_select).trigger('change');
        asset_type_select_clone.attr("data-asset-type-id",_select).val(_select).trigger('change');
        asset_type_text.text(asset_type_select_edit.find("option:selected").text().trim());
      }

      if(res.item.description.trim() == ''){
          description.text('');
          textarea.attr('data-value', '');
          edit_trigger.removeClass('hide');
          clone_textarea.attr('data-value', '').val('');

          readMoreWorkFlowDescriptionInit();
      }else{
          description.text(_text);
          textarea.attr('data-value', _text);
          edit_trigger.addClass('hide');
          clone_input.val(_copy_name).attr('data-value', _copy_name);
          clone_textarea.attr('data-value', _text).val(_text);

          readMoreWorkFlowDescriptionInit();
      }
      jQuery('#edit_workflow_modal').modal('hide');
  }

  function trigger_out_of_sync(){      
      toastr.error(translate('out_of_sync') +  '<a class="ml5 ficon-refresh" href="'+window.location.pathname+'"></a>', "", {extendedTimeOut : 0, timeOut : 0 }); 
  }

  function createWorkflow(modal, module){
    var wf_type = modal.find('form').attr('data-workflow-type');
    var module = modal.find("form").attr("data-module");

    if (modal.attr('id') === 'create-workflow-modal') {
      wf_type = ((typeof side_modal !== 'undefined') ? side_modal : modal).find('form').attr('data-workflow-type');
      if (modal.find("#module-type").find('select').length) {
        module = modal.find("#module-type").find('select').val();
      } else {
        module = modal.find("#module-type").val();
      }
    }
    var automator_path = module + '_automators',
        paths = ['admin', automator_path];
    var URL = ItilUtil.createUrl.apply(this, workspaceRoutePath(paths));
    jQuery('#new_workflow_modal-submit').text(translate('btn_creating'));
    var data = { name: modal.find('input.automator-title').val(), description: modal.find('textarea').val()};
    if (wf_type == "schedule") {
      data["workflow_type"] = 10001;
    } else if (wf_type == "subflow") {
      data["workflow_type"] = WORKFLOW_TYPE_ENUM.SUBFLOW;
    }
    if(module == "asset"){
      data.asset_type_id = modal.find('#asset_type_id_for_create').val();
    }
    if(module == "task"){
      data.task_parent_id = modal.find('select.workflow-parent-mod').val();
    }
    jQuery.ajax({
      url: URL,
      type: 'POST',
      dataType: 'JSON',
      data: data,
      success: function(res){
          if(res.status == true){
            var paths = ['admin', automator_path, res.item && res.item.id, 'edit'];
            window.location.href = ItilUtil.createUrl.apply(this, workspaceRoutePath(paths));
          } else {
            toastr.error(res.errors);
          }
      }
    }); 
  }

  function cloneWorkflow(modal){
    modal.find('.btn-primary').text(translate('btn_cloning'));
    var data = { name: modal.find('input.automator-title').val(), description: modal.find('textarea').val()};
    var module = modal.find("form").attr("data-module"),value;
    if(module == "asset"){
      data.asset_type_id = modal.find('#asset_type_id_for_clone').val();
    }
    jQuery.ajax({
      url: modal.find('input').data('url'),
      type: 'POST',
      dataType: 'JSON',
      data: data,
      success: function(res){
        if(res.status == true) {
          var paths =['admin', modal.find('form').attr('data-module')+'_automators', res.item && res.item.id, 'edit'],
          workspace_id = res.item && res.item.workspace_id;
          window.location.href = ItilUtil.createUrl.apply(this, workspaceRoutePath(paths, workspace_id));
        } else if (res.access_denied == true) {
          toastr.error(translate('access_denied'));
          window.location.reload();
        }
      },
      error: function(){        
        trigger_out_of_sync();
      }
    });   
  }

  function updateNameAndDescription(modal){  
    var module = modal.find("form").attr("data-module");  
    var data = { name: modal.find('input[name="name"]').val(), description: modal.find('textarea').val(), token: workflow_token };
    if(module == "asset"){
      data.asset_type_id = modal.find('#asset_type_id_for_edit').val();
    }
    var paths = ['admin', module_automator_path, workflow_id], 
    update_url = ItilUtil.createUrl.apply(this, workspaceRoutePath(paths));
    jQuery.ajax({
      url: update_url,
      type: 'PUT',
      dataType: 'JSON',
      data: data,
      success: function(res){
        if(modal.find('select').attr('data-asset-type-id') !== modal.find('select').val()){
          window.location.reload();
        }
        if(res.status){
            workflow_token = res.token.toString();
            updateWorkflowHeadersDOM(res, modal);
            toastr.success('Automator - '.concat('"' + res.item.name + '"').concat(' is successfully updated'));
        }else if(module == "asset" && res.errors){
          var error_label = modal.find('.workflow_asset_type_error');
          error_label.text(res.errors);
          error_label.removeClass('hide');          
          modal.find('.btn-primary').removeClass('disabled');
        }else{
            trigger_out_of_sync();
            jQuery('#edit_workflow_modal').modal('hide');
        }
      },
      error: function(){        
        trigger_out_of_sync();
        jQuery('#edit_workflow_modal').modal('hide');
      }
    });
  }

  function deleteWorkflow() {
    var paths = ['admin', module_automator_path, workflow_id], 
    delete_url = ItilUtil.createUrl.apply(this, workspaceRoutePath(paths));
    if(window.IS_WORKFLOW_CLIENT_RENDER) {
      WorkflowLifecycleService.deleteWorkflow(workflow_module, workflow_id).then(function() {
        window.location.href = ESM_UTILS.url_generator(workflowPristineData.workspace_data.current, '/admin/automators#' + moduleAutomatorHash);
      });
    }
    else {
      jQuery.ajax({
          url: delete_url,
          type: 'DELETE',
          success: function(res){
              if(res.status == true){
                window.location.href = ESM_UTILS.url_generator(workflowPristineData.workspace_data.current, '/admin/automators?workflow_type=' + workflow_type + '#' + moduleAutomatorHash);
              }
          },
          error: function(err){
            window.location.href = '/admin/automators#'+moduleAutomatorHash;
          }
      });
    }
  }

  function handleActivateSuccess(res) {
    var events = 0;
    var conditions = 0; 
    var actions = 0;
    var readers = 0;
    var schedule = 0;
    var wf_type = 'event';

    if (module !== 'alert') {
      var wf_type_id = res.item && res.item.workflow_type;
      if (wf_type_id && !isNaN(wf_type_id)) {
        if (wf_type_id == WORKFLOW_TYPE_ENUM.SUBFLOW) {
          wf_type = 'subflow';
        } else {
          wf_type = 'schedule';
        }
      }
    }
    
    if(window.isWaasBasedAssetWorkflow) {
      wf_type = 'event';
    }
    workflowEditor.nodes.each(function(i, e){
      if(i.block_type == 'EVENT'){
        events += 1;
      }else if(i.block_type == 'SCHEDULE') {
        schedule += 1;
      }else if(i.block_type == 'ACTION'){ 
        actions += 1;
      }else if(i.block_type == 'CONDITION'){
        conditions += 1;
      }
      else if (i.block_type == 'READER'){
        readers += 1;
      }
    });

    if (wf_type === 'subflow') {
      toastr.success(I18n.t('js_translations.workflows.subflows.subflow_published'));
    } else {
      toastr.success(I18n.t('js_translations.workflow_general.activation_msg', {wf_title:  workflowEditor.workflow_title_elm.text()}));
    }

    setTimeout(function() {
      window.location.href = ESM_UTILS.url_generator(workflowPristineData.workspace_data.current, '/admin/automators?workflow_type=' + wf_type + '#' + moduleAutomatorHash);
   }, 500);
  }

  function activateClientWorkflow(btn) {
    if(typeof WORKFLOW_DATA != 'undefined') {
      WorkflowLifecycleService.editWorkflow(workflow_module, workflow_id, {
        name: WORKFLOW_DATA.name,
        workflow_type: WORKFLOW_DATA.workflow_type,
        token: (typeof workflow_token != 'undefined') && workflow_token,
        status: WORKFLOW_STATES_ENUM.IN_PROGRESS
      }).then(function(resp) {
        handleActivateSuccess({item: resp})
      }).catch(function() {
        btn.removeClass('disabled');        
        trigger_out_of_sync();
      });
    }
  }

  function validateAndPublishSubflow() {
    if (window.workflowEditor.isCanvasValid()) {
      const subflowConfigData = workflowModal.wfSubflowConfig.getData();
      if (subflowConfigData && !(subflowConfigData.output_data || []).length) {
        jQuery('#subflow-config-output-prompt-trigger').trigger('click');
      } else {
        if (jQuery('#referenced-workflows-btn').is(':visible')) {
          jQuery('#referenced-workflows-btn')
            .trigger('click', 'publish');
        } else {
          activateWorkflow();
        }
      }
    } else {
      toastr.error(I18n.t('js_translations.workflows.subflows.error.publish_validation'));
    }
  }

  function toggleActivateDropdown() {
    if((workflowPristineData.non_installed_used_apps || []).length) {
      toastr.error(I18n.t('js_translations.workflows.activation_app_error', {app_list: workflowPristineData.non_installed_used_apps.join(', ')}));
    } else {
      if (window.isSubflow) {
        validateAndPublishSubflow();
        return;
      }

      if (window.workflowEditor.isCanvasValid()) {
        jQuery('.canvas_error').removeClass('inline-block');
        jQuery('#activate_workflow').trigger('click');
      } else {
        jQuery('.canvas_error').addClass('inline-block');
      }
      window.workflowEditor.adjustHeaderTitle();
    }
  }

  function activateWorkflow(btn){
    var paths = ['admin', module_automator_path, workflow_id, 'publish'], 
    activate_url = ItilUtil.createUrl.apply(this, workspaceRoutePath(paths));
    jQuery.ajax({
      url: activate_url,
      type: 'PUT',
      data: { token: workflow_token },
      success: function(res){
          if(res.status){
            handleActivateSuccess(res);
          }else{
            btn && btn.removeClass('disabled');
            if(res.errors)
              toastr.error(res.errors);              
            else
              trigger_out_of_sync();
          }
      },
      error: function(){
        btn && btn.removeClass('disabled');
        trigger_out_of_sync();
      }
    });
  }

  function successToastr(count, key) {
    if (count > 1) {
      toastr.success(I18n.t('js_translations.workflows.bulk_' + key));
    } else {
      toastr.success(I18n.t('js_translations.workflows.single_' + key));
    }
  }

  function handleWorkflowRestoreFailure(err) {
    if (err.status === 400) {
      var errResponse = JSON.parse(err.responseText);
      toastr.error(errResponse.errors[0].message);
    } else {
      toastr.error(I18n.t('js_translations.something_went_wrong_msg'));
    }
  }

  function handleWorkflowStateChange(action, method, data, modal, actionTriggerBtn) {
    var path = { soft_delete: '', delete_forever: '/delete-forever', restore: '/restore' }[action];
    var moduleId = +jQuery('.workflow-container').attr('data-module-id');
    privateApiAjax({
      url: WORKFLOW_APIS.workflow(moduleId, workflowPristineData.workspace_data.current, workflow_id) + path,
      type: method,
      data: data ? ItilUtil.jsonStringifyWrapper(data) : undefined,
      success: function(res) {
        if (modal) modal.modal('hide');
        handleWorkflowStateChangeSuccess(action);
      },
      error: function(err) {
        if (modal) modal.modal('hide');
        if (action === 'soft_delete' && err.status === 400) {
          var errResponse = JSON.parse(err.responseText);
          return toastr.error(errResponse.errors[0].message);
        } else if (action === 'restore') {
          handleWorkflowRestoreFailure(err);
          actionTriggerBtn.removeClass('disabled');
        } else {
          toastr.error(I18n.t('js_translations.something_went_wrong_msg'));
          actionTriggerBtn.removeClass('disabled').text(translate('delete'));
        }
      }
    });
  }

  function handleWorkflowStateChangeSuccess(action) {
    toastr.success(I18n.t('js_translations.workflows.' + action + '_success_msg', { wf_title: workflow_name }));
    if (action  === 'restore') {
      window.location.reload();
    } else {
      if (workflow_type === 'schedule') {
        window.location.href = ESM_UTILS.url_generator(workflowPristineData.workspace_data.current, '/admin/automators?workflow_type=' + workflow_type + '#' + moduleAutomatorHash);
      } else {
        window.location.href = ESM_UTILS.url_generator(workflowPristineData.workspace_data.current, '/admin/automators#' + moduleAutomatorHash);
      }
    }
  }

  function bulkRestore(restoreBtn, modal) {
    var selectedIds = Object.keys(bulkRestoreMeta);
    privateApiAjax({
      url: WORKFLOW_APIS.workspaceList(null, wsDetails.workspace_data.current) + '/bulk-restore',
      type: 'PUT',
      data: ItilUtil.jsonStringifyWrapper({ workflows: selectedIds }),
      success: function(res) {
        if (modal) modal.modal('hide');
        if (selectedIds.length === 1) {
          var restored = bulkRestoreMeta[selectedIds[0]];
          toastr.success(I18n.t('js_translations.workflows.restore_success_msg', { wf_title: restored.name }));
          window.location.href = jQuery('[data-id="' + restored.id + '"]').closest('.trash-workflow').find('.link').attr('href');
        } else {
          successToastr(selectedIds.length, 'restore_success_msg');
          jQuery('.trash-select input').prop('checked', false).trigger('change');
        }
      },
      error: function(err) {
        handleWorkflowRestoreFailure(err);
      },
      complete: function() {
        restoreBtn.removeClass('disabled');
      }
    });
  }

  function bindEvents(){
    jQuery(document).off('modal_service');    

    jQuery(document).on('click.modal_service', '#inactive_workflow_modal-submit', function(){
      window.location.href = jQuery('#inactive_workflow_modal_btn').data('url');
    });

    jQuery(document).on('click.modal_service', '#delete_workflow_modal-submit', function(e){
      var submitBtn = jQuery(this);
      submitBtn.addClass('disabled').text(translate('btn_deleting'));

      var modal = submitBtn.closest('.modal');
      var softDelete = modal.data().source.data('soft-delete');
      if (softDelete) {
        var data = { deleted: true, token: workflow_token };
        handleWorkflowStateChange('soft_delete', 'PUT', data, modal, submitBtn);
      } else {
        deleteWorkflow();
      }
    });

    jQuery(document).on('click.modal_service', '#delete-forever-modal-submit', function(e){
      var submitBtn = jQuery(this);
      submitBtn.addClass('disabled').text(translate('btn_deleting'));
      handleWorkflowStateChange('delete_forever', 'DELETE', null, submitBtn.closest('.modal'), submitBtn);
    });

    jQuery(document).on('click.modal_service', '#restore-btn', function(e){
      var restoreBtn = jQuery(this);
      restoreBtn.addClass('disabled');
      var data = { deleted: false, token: workflow_token, module_id: +jQuery('.workflow-container').attr('data-module-id') };
      handleWorkflowStateChange('restore', 'PUT', data, null, restoreBtn);
    });

    jQuery(document).on('click.modal_service', '#empty-trash-modal-submit', function(e){
      var submitBtn = jQuery(this);
      submitBtn.addClass('disabled');
      privateApiAjax({
        url: WORKFLOW_APIS.workspaceList(null, wsDetails.workspace_data.current) + '/empty-trash',
        type: 'DELETE',
        success: function(res) {
          submitBtn.closest('.modal').modal('hide');
          toastr.success(I18n.t('js_translations.workflows.empty_trash_success_msg'));
          jQuery('.trash-select input').prop('checked', false).trigger('change');
        },
        error: function(err) {
          toastr.error(I18n.t('js_translations.something_went_wrong_msg'));
        },
        complete: function() {
          submitBtn.removeClass('disabled');
        }
      });
    });

    jQuery(document).on('click.modal_service', '#bulk-delete-forever-modal-submit', function(e){
      var submitBtn = jQuery(this);
      submitBtn.addClass('disabled');
      var selectedWorkflows = [];
      jQuery('.trash-select [type="checkbox"]:checked').each(function() {
        selectedWorkflows.push(this.dataset.id);
      });
      privateApiAjax({
        url: WORKFLOW_APIS.workspaceList(null, wsDetails.workspace_data.current) + '/bulk-delete-forever',
        type: 'PUT',
        data: ItilUtil.jsonStringifyWrapper({ ids: selectedWorkflows }),
        success: function(res) {
          submitBtn.closest('.modal').modal('hide');
          successToastr(selectedWorkflows.length, 'delete_forever_success_msg');
          jQuery('.trash-select input').prop('checked', false).trigger('change');
        },
        error: function(err) {
          toastr.error(I18n.t('js_translations.something_went_wrong_msg'));
        },
        complete: function() {
          submitBtn.removeClass('disabled');
        }
      });
    });

    jQuery(document).on('click.modal_service', '#bulk-restore-btn', function(e) {
      var restoreBtn = jQuery(this);
      restoreBtn.addClass('disabled');
      bulkRestoreMeta = {};
      
      jQuery('.trash-select [type="checkbox"]:checked').each(function() {
        bulkRestoreMeta[this.dataset.id] = {
          id: +this.dataset.id,
          name: this.dataset.name,
          module_id: +this.dataset.moduleId
        };
      });
      bulkRestore(restoreBtn)
    });

    jQuery(document).on('click.modal_service', '.delete-btn', function(e) {
      jQuery('#bulk-delete-forever-modal .confirmation-msg').toggleClass('bulk', jQuery('.trash-select [type="checkbox"]:checked').length > 1);
      jQuery('#bulk-delete-forever-modal-trigger').trigger('click');
    });

    jQuery(document).on('click.modal_service', '#workflow-confirm-cancel', function(){
      var performer = jQuery('#performing_agents');
      var values = performer.val();
      var any_index = jQuery.inArray('--', values);
      if(any_index != -1){ values.splice(any_index, 1); }
      performer.select2("val", values);
      jQuery('#s2id_performing_agents input').show();
      jQuery('.modal_confirm').addClass('hide');
    });

    jQuery(document).on('click.modal_service', '#workflow-confirm-done', function(){
      var performer = jQuery('#performing_agents');
      performer.select2("val", ["--"]);
      jQuery('#s2id_performing_agents input').show();
      jQuery('.modal_confirm').addClass('hide');
    });

    jQuery(document).on('click.modal_service', '.workflow_activate_btn', function(e){
      toggleActivateDropdown();
    });

    jQuery(document).on('click.modal_service', '#activate_workflow_modal-submit', function(e){
      jQuery(this).addClass('disabled');
      e.preventDefault();
      if(window.workflowEditor.isCanvasValid()){
        jQuery('.canvas_error').removeClass('inline-block');
        if(window.IS_WORKFLOW_CLIENT_RENDER) {
          activateClientWorkflow(jQuery(this));
        }
        else {
          activateWorkflow(jQuery(this)); 
        }       
      }
      return false;
    });

    jQuery(document).on('click.modal_service', '.trigger_edit_description', function(){
      jQuery('#edit_workflow_btn').trigger('click');
    });

    jQuery(document).on('click.modal_service', '#deactivate_workflow_btn', function(){
      jQuery('.activate_deactivate_form').submit();
    });

    jQuery(document).on('click.modal-service', '.workflow-state-btn', function() {
      if(window.IS_WORKFLOW_CLIENT_RENDER && typeof WORKFLOW_DATA != 'undefined' && WORKFLOW_DATA.status === WORKFLOW_STATES_ENUM.ACTIVE) {
        WorkflowLifecycleService.editWorkflow(workflow_module, workflow_id, {
          name: WORKFLOW_DATA.name,
          workflow_type: WORKFLOW_DATA.workflow_type,
          token: (typeof workflow_token != 'undefined') && workflow_token,
          status: WORKFLOW_STATES_ENUM.INACTIVE
        }).then(function() {
          window.location.reload();
        });
      }
      else {
        toggleActivateDropdown();
      }
    });

    jQuery(document).on('click.modal_service', '#workflow_types a',function(e){
      var module = jQuery(e.target).data('module');
      var modal = jQuery('#new_workflow_modal');
      modal.find('form').attr('data-module', module);
      jQuery('#new_workflow_btn').attr('title', translate(module+'_workflow_new'));
      modal.find('.asset-type-wrapper').hide();
      modal.find('.workflow_parent_mod_cont').hide();
      switch(module){
        case "asset":
            modal.find('#asset_type_id_for_create').val(all_asset_id).trigger('change');
            modal.find('.asset-type-wrapper').show();
            break;
        case "task":
            modal.find('.workflow-parent-mod').val(task_parent_default_id).trigger("change");
            modal.find('.workflow_parent_mod_cont').show();
            break;
      }
      modal.find('.modal-title').text(translate(module+'_workflow_new'));
      modal.find('form input.text').attr('placeholder', translate('example_title') + translate(module));
      modal.find('form textarea').attr('placeholder', translate('example_description') + translate(module) + translate('example_description_to'));
      jQuery('#new_workflow_btn').trigger('click');
    });

    function restoreFieldState(target){
      var form;
      if(jQuery(target).is('.modal')){
        form = jQuery(target).find('form');
      }else{
        form = jQuery('#'.concat(jQuery(target).parents('.custom_modal').attr('id')));
      }
      
      var title = form.find('input.text');
      var description = form.find('textarea');
      title.val(title.attr('data-value'));
      description.val(description.attr('data-value'));
    }

    jQuery(document).on('click.modal_service', '#edit_workflow_modal-cancel, #edit_workflow_modal .close, #clone_workflow_modal-cancel, #clone_workflow_modal .close', function(e){
      restoreFieldState(e.target);
    });

    jQuery(document).on('hidden', '#edit_workflow_modal, #clone_workflow_modal', function(e){
      restoreFieldState(e.target);
    });

    jQuery(document).on('shown', '.custom_modal', function(){
      jQuery('body').css({'overflow':'hidden'});
      var select;
      if(jQuery(this).attr('id') == 'new_workflow_modal'){
        jQuery(this).find('input.text').focus(); 
        if(jQuery("#new_workflow_modal-content .workflow-service-form").attr('data-module') == "asset"){
          select = jQuery("#asset_type_id_for_create");
        }
      }else if (jQuery(this).attr('id') == 'edit_workflow_modal' || jQuery(this).attr('id') == 'clone_workflow_modal'){
        if(jQuery(".workflow-service-form").attr('data-module') == "asset"){
          if(jQuery(this).attr('id') == 'edit_workflow_modal') {
            select = jQuery("#asset_type_id_for_edit");
          }else{
            select = jQuery(this).find('#asset_type_id_for_clone');
          }
          select.val(select.attr("data-asset-type-id")).trigger('change');
          if(select.attr("data-asset-type-id") !== all_asset_id){
            select.prop("disabled", true);
          }
          jQuery(this).find('.asset-type-wrapper').show();
          jQuery(this).find('.workflow_parent_mod_cont').hide();
        }else if(jQuery(".workflow-service-form").attr('data-module') == "task"){
          jQuery(this).find('.asset-type-wrapper').hide();
          jQuery(this).find('.workflow_parent_mod_cont').show();
          jQuery(this).find('.workflow-parent-mod').prop("disabled", true);
        }else{
          jQuery(this).find('.asset-type-wrapper').hide();
          jQuery(this).find('.workflow_parent_mod_cont').hide();
        }
      }else if (jQuery(this).attr('id') == 'clone_workflow_indexpage_modal'){
        if(jQuery(this).find(".workflow-service-form").attr('data-module') == "asset"){
          select = jQuery(this).find('#asset_type_id_for_clone');
        }else if(jQuery(this).find(".workflow-service-form").attr('data-module') == "task"){
          jQuery(this).find('.workflow_parent_mod_cont').show();
          jQuery(this).find('.workflow-parent-mod').prop("disabled", true);
        }
      }

      if(select){
        jQuery('.workflow_asset_type_msg').addClass('hide');
        if(!select.attr("tree-enabled")){
          select.select2("destroy");
          ItilUtil.addPathInfoToAssetTypeSelect2(select);
          select.attr("tree-enabled",true);
        }
        select.on('change', function(e) {
          if(!jQuery(select.target).attr("disabled") && select.val()!= "0"){
            jQuery('.workflow_asset_type_msg').removeClass('hide');
          }else{
            jQuery('.workflow_asset_type_msg').addClass('hide');
          }
        });
      
      }
    });

    jQuery(document).on('hidden', '.custom_modal', function(){
      var target = jQuery(this);
      jQuery('body').css({'overflow':'auto'});
      var form = target.find('form');
      target.find('.workflow_name_error').addClass('hide');
      target.find('.workflow_asset_type_error').addClass('hide');
      target.find('label.error').remove();
      target.find('.workflow_parent_mod_cont').hide();
      form.find(':input').removeClass('error');
      if(form.length && target.is('#new_workflow_modal')){
        form[0].reset();
      }
    });

    // index page clone modal
    jQuery(document).on('click.modal_service', '.clone_workflow_btn', function(e){
      var data = this.dataset;
      var modal = jQuery('#clone_workflow_indexpage_modal');

      modal.find('form').attr({
        'data-module': data.module,
        'data-workflow-type': data.workflowType,
        'data-id': data.id,
        'data-workspace-id': data.workspaceId
      });
      modal.find('input.automator-title').attr('data-url', data.url).val(translate('copy_of').concat(unescapeHtml(data.name)));
      modal.find('textarea').val(unescapeHtml(data.description));
      modal.find('.asset-type-wrapper').hide();
      modal.find('.workflow_parent_mod_cont').hide();

      if (data.module === 'asset') {
        modal.find('#asset_type_id_for_clone').val(data.assetTypeId).trigger('change');
        modal.find('#asset_type_id_for_clone').prop("disabled", data.assetTypeId !== all_asset_id);
        modal.find('.asset-type-wrapper').show();
      } else if (data.module === 'task') { 
        modal.find('.workflow-parent-mod').prop("disabled", true).val(data.parentId).trigger('change');
        modal.find('.workflow_parent_mod_cont').show();
      }

      jQuery('#clone_workflow_indexpage_btn').trigger('click');
    });
    
    jQuery(document).on('keydown.modal_service', '.custom_modal form input.text, .custom_modal form textarea', function(e){
      if(e.which == 13 && !e.shiftKey){
        jQuery(e.target).parents('.workflow-service-form').submit();
        return false;
      }
    });
    
    jQuery(document).on('focus.modal_service, input.modal_service', '.custom_modal form input.text, .custom_modal form textarea, .has-counter', function(e){
      var target = jQuery(e.target);
      var form = target.closest('form');
      var inputCounterEl = form.find('.input_counter');
      var textareaCounterEl = form.find('.textarea_counter');

      if(target.is('input.text')){
        target.val().length == 0 ? inputCounterEl.text('255') : inputCounterEl.text(255 - target.val().length);
      }else if(target.is('textarea')){
        target.val().length == 0 ? textareaCounterEl.text('650') : textareaCounterEl.text(650 - target.val().length);
      }
    });

    jQuery(document).on('submit.modal_service', '.custom_modal.has_name_check', function(e) {
      e.preventDefault();
      var modal = jQuery(this);
      var form = modal.find('form');
      
      if (form.valid()) {
        var data = form[0].dataset;
        var value = modal.find('input').val();

        if(data.module === 'alert' || (window.isWaasBasedAssetWorkflow)) {
          if(data.type === 'clone') {
            var payload = {
              name: value,
              description: modal.find('textarea').val()
            };
            var meta = {
              id: data.id,
              workspaceId: data.workspaceId 
            };
            WorkflowLifecycleService.checkName(data.module, meta, payload).then(function(res) {
              if (!res.status) {
                WorkflowLifecycleService.cloneWorkflow(data.module, meta, payload);
              } else {
                modal.find('label.error[for="name"]').addClass("hide");
                modal.find(".workflow_name_error").removeClass("hide");
              }
            });
          } else  {
            var editWorkflowPayload = {
              name: value,
              description: modal.find('textarea').val(),
              token: (typeof workflow_token != 'undefined') && workflow_token,
              workflow_type: WORKFLOW_DATA.workflow_type,
              status: WORKFLOW_DATA.status
            };

            if(workflow_name.toLocaleLowerCase() !== value.toLocaleLowerCase()) {
              WorkflowLifecycleService.checkName(workflow_module, {workspaceId: CURRENT_WS_ID}, {
                name: value,
                description: modal.find('textarea').val()
              }).then(function(res) {
                if (!res.status) {
                  WorkflowLifecycleService.editWorkflow(workflow_module, workflow_id, editWorkflowPayload).then(function(resp) {
                    window.location.reload();
                  });
                } else {
                  modal.find('label.error[for="name"]').addClass("hide");
                  modal.find(".workflow_name_error").removeClass("hide");
                }
              });
            } else {
              WorkflowLifecycleService.editWorkflow(workflow_module, workflow_id, editWorkflowPayload).then(function(resp) {
                window.location.reload();
              });
            }
          }
        } else {
          var paths = ['admin', data.module + '_automators', '?'];
          if (this.id !== 'edit_workflow_modal' || workflow_name.toLocaleLowerCase() !== value.toLocaleLowerCase()) {
            paths = ['admin', data.module + '_automators', 'check_name', '?'];
          }
          jQuery.ajax({
            url: ItilUtil.createUrl.apply(this, workspaceRoutePath(paths)).concat('q=' + value),
            type: 'GET',
            success: function(res) {
              workflowActions(res, modal);
              if(!res.status) {
                workflow_name = value;
              }
            }
          });
        }
      }

      return false;
    });

    var forms = jQuery('.workflow-service-form');
    for(var i=0; i < forms.length; i++){
      jQuery(forms[i]).validate({ 
        focusInvalid: false,
        errorPlacement: function(error, element){
          jQuery(element).after(error);
          var name_error = element.parents('form').find('.workflow_name_error');
          if(name_error.is(':visible')){
            name_error.addClass('hide');
          }
        }  
      }); 
    }

    // Subflow modal event handlers
    jQuery(document).on('click.modal_service', '#publish-subflow-confirm-modal-submit', function(e) {
      activateWorkflow(jQuery(this));
    });

    jQuery(document).on('click.modal_service', '#subflow-config-output-prompt-cancel', function(e) {
      if (jQuery('#referenced-workflows-btn').is(':visible')) {
        jQuery('#referenced-workflows-btn')
          .trigger('click', 'publish');
      } else {
        activateWorkflow(jQuery(this));
      }
    });

    jQuery(document).on('click.modal_service', '#delete-active-subflow-btn', function(e) {
      if (jQuery('#referenced-workflows-btn').is(':visible')) {
        jQuery('#referenced-workflows-btn')
          .trigger('click', 'delete');
      } else {
        jQuery('#delete_workflow_btn').trigger('click');
      }
    });
  }

  return {
    bindEvents: bindEvents,
    workflowActions: workflowActions
  }  
}

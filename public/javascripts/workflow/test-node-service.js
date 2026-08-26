// Contains all the test/preview action related code. ex: Test App, Test Webhook

var TestNodeService = (function($) {
    var methods = {};

    // For test web-hook functionality
    methods.TestWebhook = function(dataId){
        var webhook = jQuery('.workflow-webhook[data-id=trigger_webhook_'+dataId+']');
        this.parseUrl = function(url) {
            var scheme = /^\w+:\/\//.exec(url);
            var i = 0;
            if (scheme) {
                i = scheme[0].length + 1;
            }
            var slashIndex = url.indexOf('/', i);
            if (slashIndex === -1) {
                return {
                    domain: url,
                    restUrl: ''
                };
            }
            return {
                domain: url.slice(0, slashIndex),
                restUrl: url.slice(slashIndex)
            };
        }
        this.setAuthHeader = function(){
            this.authHeader = "";
            if (this.username != undefined && this.password != undefined){
                this.authHeader = { "Authorization": "Basic " + btoa(this.username + ":" + this.password) };
            } else if (this.apiToken != undefined){
                this.authHeader = { "Authorization": this.apiToken};
            }
        }
        this.setUrlParams = function (){
            // http_request_proxy expects domain and rest path as separate params.
            var parsedUrl = this.parseUrl(this.url);
            this.domain = parsedUrl.domain;
            this.restUrl = parsedUrl.restUrl;
        }
        this.setContentType = function(){
            // do not set for get and delete methods.
            if(this.method == "get" || this.method == "delete")
                return;
            var contTypeCode = webhook.find('input[name=content_type_'+ dataId +']:checked').val();
            if(contTypeCode == "1")
                this.contentType = "application/xml";
            else if(contTypeCode == "3")
                this.contentType = "application/x-www-form-urlencoded";
            else
                this.contentType = "application/json";
        }
        this.setBody = function(){
            this.body = webhook.find("textarea[name='params'][data-id="+ dataId +"]").val();
        }
        this.setMethod = function(){
            // get, post etc methods might be translation specific. Just get the method by index of dropdown and pass it with params.
            var methodArr = ["get", "post", "put", "patch", "delete"];
            var methodIndex = webhook.find("select.webhook_type").val()-1;
            this.method =  methodArr[methodIndex];
        }
        this.setTestParams = function(){
            var form_json = {};
            FilterMethods.formatTestParamData(form_json, true);
            this.test_params = form_json.test_params;
        }
        this.buildJson = function(){
            const result = {
                check_status_code : true,
                method: this.method,
                domain: this.domain,
                rest_url: this.restUrl,
                username: this.username,
                password: this.password,
                api_token: this.apiToken,
                auth_header: this.authHeader,
                content_type: this.contentType,
                body: this.body,
                custom_headers_data: this.headersParams,
                test_workflow_webhook: true,
                credential_id: this.credentialId
            };
            FilterMethods.formatTestParamData(result, true);
            result.test_params = this.test_params;
            return ItilUtil.jsonStringifyWrapper(result);
        }
        this.setReqHeaders = function(){
            var headersHash = {};
            if(webhook.find('input[name="custom_headers_check"]').is(':checked') ){
                webhook.find('.list-header-rows .header_data_row').each( function(index, element){
                    headersHash[jQuery(element).find('.header_key_specific').val()] = jQuery(element).find('.header_value_specific').val();
                })
            }
            this.headersParams = headersHash;
        }
        this.setCredentialId = function(){
            this.credentialId = '';
            var val = webhook.find('input.credential-select').val();
            if(val && val !== '' && val !== '-1'){
               this.credentialId = val;
            }
        }

        // set the parameters
        this.apiToken = webhook.find("input[name='api_key']").val();
        this.username = webhook.find("input[name='username']").val();
        this.url = webhook.find("textarea[name='url']").val();
        this.password = webhook.find("input[name='password']").val();
        this.setMethod();
        this.setContentType();
        this.setBody();
        this.setUrlParams();
        this.setAuthHeader();
        this.setReqHeaders();
        this.setTestParams();
        this.setCredentialId();
    }
    
    // To check if placeholder is present in the params
    methods.isPlaceholderPresent = function(data, matchFound){
       var exp = new RegExp("\{{[^)]*\}}"); // look for {{ }} placeholders
       jQuery.each(data, function(index, ele) {
          matchFound = exp.test(ele);
            if (matchFound) { 
                return false; 
            }
          });
       return matchFound
    };

    // For Webrequest node
    methods.testWebreqAction = function() {
        var formData = {};
        var node_id = jQuery('.node.open').data('wf_node'),
        $webLoader = jQuery('#test-web-loader'), $testBtn = jQuery('.webrequest-btn');
        $webLoader.removeClass('hide');
        $testBtn.addClass('disabled');
        jQuery('.test_webreq .test-info-msg').show();
        jQuery('.test_webreq .test-error-msg').hide();
        function onSuccessTestWebReq(res) {
            if(res.status_code && (res.status_code < 299 && res.status_code > 199)){
                TestNodeService.previewWebrequest(node_id, formData.preview_webreq_code);
            }
            else if (res.status_code == 400){
                jQuery('.back_to_request').trigger('click');
                toastr.error(res.message);
                failed = true;
            }
            else if(res.status_code === 306){
                jQuery('.back_to_request').trigger('click');
                toastr.error(I18n.t('js_translations.wf_webrequest.osr_not_present'));
                failed = true;
            }
            else{
               jQuery('.back_to_request').trigger('click');
               toastr.error(I18n.t('js_translations.common.something_went_wrong'));
               failed = true;
            }
        }

        function onComplete() {
            if(failed){
                $testBtn.removeClass('disabled');
                $webLoader.addClass('hide');
            }
        }

        function onError() {
            jQuery('.back_to_request').trigger('click');
            toastr.error(I18n.t('js_translations.common.something_went_wrong'));
            
        }

        if (jQuery('.workflow-form.webrequest').valid()) {
            var formData = jQuery('.workflow-form.webrequest').serializeObject();
            var osr_config = jQuery('.osr_config').select2('data');
            if(osr_config){
                formData['osr_config'] = { 'name': osr_config['name'] };
                formData['osr_config'] = { 'name': osr_config['name'] };
            }
            FilterMethods.formatWebReqData(formData, true);
            formData.preview_webreq_code = workflow_module + "_" + workflow_id + "_" + node_id;
            formData.node_id = node_id;
            formData.node_label_id = jQuery('.node.open').data('label_id');
            formData.node_type = 'webrequest';
            var failed = false;
            jQuery('.json-response-data, #sample_table_response, .json-headers-data, #sample_table_headers').html(JST["workflow/templates/shimmer_method"]);
            var paths = ESM_UTILS.workspacePathArray(['admin', workflow_module + '_automators', workflow_id, 'test_app_action'], workflowModal);
            if(window.IS_WORKFLOW_CLIENT_RENDER) {
                WorkflowLifecycleService.testAppAction(workflow_module, workflow_id, formData, onComplete).then(function(res) {
                    onSuccessTestWebReq(res);
                }).catch(function() {
                    $testBtn.removeClass('disabled');
                    $webLoader.addClass('hide');
                });
            }
            else {
                jQuery.ajax({
                    url: ItilUtil.createUrl.apply(this, paths),
                    type: 'post',
                    dataType: 'json',
                    data: formData,
                    success: onSuccessTestWebReq,
                    error: onError,
                    complete: onComplete
                });
            }
        } else {
            $webLoader.addClass('hide');
            $testBtn.removeClass('disabled');
        }
    };
    
    // For Expression node
    methods.testExppression = function(node_type, $testBtn) {
        var error_code,
            expr_form = jQuery('.workflow-form.'+node_type);
       
       if (expr_form.valid()) {
            var formData = expr_form.serializeObject(),
                test_error_result = expr_form.find('.test-expr-error-result'),
                $expLoader = jQuery('#test-exp-loader');
        
            FilterMethods.formatExpNodeData(formData, node_type, true);

            $expLoader.removeClass('hide');
            jQuery('#place-dialog .x_close').trigger('click');
            $testBtn.addClass('disabled');
            formData.validate = false;
            var paths = ESM_UTILS.workspacePathArray(['admin', workflow_module + '_automators', workflow_id, 'test_expr_action'], workflowModal);
            jQuery.ajax({
                url: ItilUtil.createUrl.apply(this, paths),
                type: 'post',
                dataType: 'json',
                data: formData,
                success: function(res) {
                    if(res.success){
                        var expr_error_result = expr_form.find('.test-expr-error-result');
                        if(!expr_error_result.hasClass('hide')){
                            expr_error_result.addClass('hide')
                        }
                        jQuery('#workflow-modal').addClass('expand has-test-results');
                        expr_form.find('.test-results-pane').removeClass('hide');
                        expr_form.find('.test-expr-result .result_value').text(res.response.result);
                        jQuery('.test-results-pane').show();
                    }
                    else{
                        expr_form.find('.test-expr-result .result_value').text('');
                        test_error_result.removeClass('hide');
                        error_code = res.response.code;
                        test_error_result.find('.error_message').text(I18n.t('js_translations.wf_expression.error_codes.error_'+error_code));
                    }
                },
                error: function() {
                    toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                },
                complete: function() {
                    $testBtn.removeClass('disabled');
                    $expLoader.addClass('hide');
                }
            });
        }
    }

    // For Orch node
    methods.testAppAction = function() {
        var formData = {};
        var matchFound = false;
        var exp = new RegExp("\{{[^)]*\}}"); // look for {{ }} placeholders
        var orch_params = jQuery(".workflow-custom-app textarea");
        var node_id = jQuery('.node.open').data('wf_node');
        $appLoader = jQuery('#test-app-loader'), $testBtn = jQuery('.test-app-new-btn');
        $appLoader.removeClass('hide');
        $testBtn.addClass('disabled');
        jQuery('#test-app-action .test-info-msg').show();
        jQuery('#test-app-action .test-error-msg').hide();
      
        if (jQuery('.workflow-form.orchestration').valid()) {
            var formData = workflowModal.parseBlockForm(jQuery(workflowModal.form).find(':input').serializeArray(), false)[0],
                failed = false;
            FilterMethods.formatTestParamData(formData, true);

            var osr_config = jQuery('.osr_config').select2('data');

            formData['osr_config'] = { 'name': osr_config['name'] };

            formData.preview_code = workflow_module + "_" + workflow_id + "_" + node_id;
            formData.node_id = node_id;
            formData.node_type = 'orchestration'
            formData.node_label_id = jQuery('.node.open').data('label_id');
            if(window.IS_WORKFLOW_CLIENT_RENDER) {
                WorkflowLifecycleService.testOrchAppActions(workflow_module, workflow_id, formData).then(function(res) {
                    TestNodeService.previewAppResponse(node_id, formData.preview_code);
                }).catch(function(){
                    jQuery('#hide-app-preview').trigger('click');
                    toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                    failed = true;
                }).finally(function(){
                    if(failed){
                        $appLoader.addClass('hide');
                        $testBtn.removeClass('disabled');
                    }
                })
            } else {
                var paths = ESM_UTILS.workspacePathArray(['admin', workflow_module + '_automators', workflow_id, 'test_app_action'], workflowModal);
                jQuery.ajax({
                    url: ItilUtil.createUrl.apply(this, paths),
                    type: 'post',
                    dataType: 'json',
                    data: formData,
                    success: function(res) {
                        TestNodeService.previewAppResponse(node_id, formData.preview_code);
                    },
                    error: function() {
                        jQuery('#hide-app-preview').trigger('click');
                        toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                        failed = true;
                    },
                    complete: function(){
                        if(failed){
                            $appLoader.addClass('hide');
                            $testBtn.removeClass('disabled');
                        }
                    }
                });
            }
        } else {
            $appLoader.addClass('hide');
            $testBtn.removeClass('disabled');
        }
    };
    methods.previewReaderResp = function(res) {
        var output = res.data;
        var tbody = '';
        if(jQuery.isEmptyObject(output)) {
            tbody += "<div class='no-reader-result'>"+I18n.t('js_translations.itil_table_ui.empty_view')+"</div>"
        } else {
            jQuery.each(output, function(key, val){
                if(typeof(val) === "object") {
                    val = JSON.stringify(val);
                }
                tbody += "<tr>"+
                    "<td>"+ key +"</td>"+
                    "<td>"+
                    "<div class='output-val'>"+ (val === null ? 'null' : escapeHtml(val)) +"</div>"+
                    "</td>"+
                    "</tr>";
            });
        }

        jQuery('#app-output-list').html("<table>"+tbody+"</table>");
        jQuery('#workflow-modal').off('.preview').on('hide.bs.modal.preview', function(){
            jQuery('#workflow-modal').off('.preview');
        });
    };

    methods.previewReaderResult = function() {
        var formData = getReaderFiltersData();
        // var obj = formData.evaluate_type;
        var exp = new RegExp("\{{[^)]*\}}"); // look for {{ }} placeholders
        var condition = formData.all;
        var matchFound = false;
        var node_id = jQuery('.node.open').data('wf_node');
        if(condition.length === 0) {
            return false;
        }
        jQuery.each(condition, function(index, ele){
            if(ele.parent_value !== undefined || exp.test(ele.value)) {
                matchFound = true;
                return false;
            }
        });
        if(matchFound) {
            jQuery('.preview-error-msg').show();
        } else{
            formData.preview_code = workflow_module+"_"+workflow_id+"_"+node_id;
            formData.node_id = node_id;
            formData.node_label_id = jQuery('.node.open').data('label_id');
            jQuery('#app-output-list').html(JST["workflow/templates/shimmer_method"]);
            jQuery('#test-app-preview').show();
            if(window.IS_WORKFLOW_CLIENT_RENDER) {
                WorkflowLifecycleService.previewReader(workflow_module, workflow_id, lookup_id, formData).then(function(res) {
                    TestNodeService.previewReaderResp(res);
                }).catch(function() {
                    jQuery('#hide-app-preview').trigger('click');
                    toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                });
            } else  {
                var paths = ESM_UTILS.workspacePathArray(['admin', workflow_module + '_automators', workflow_id, 'reader_preview'], workflowModal);
                jQuery.ajax({
                    url: ItilUtil.createUrl.apply(this, paths),
                    type: 'post',
                    dataType: 'json',
                    data: formData,
                    success: function(res){
                        TestNodeService.previewReaderResp(res);
                    },
                    error: function(){
                        jQuery('#hide-app-preview').trigger('click');
                        toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                    }
                });
            }
        }
    };

    // To render response when test action is performed on Webrequest node
    methods.previewWebrequest = function(node_id, preview) {
        TestNodeService.callPreviewAction(preview, 'webrequest', '.back_to_request');
    };
    
    // To render response when test action is performed on App node
    methods.previewAppResponse = function(node_id, preview_code) {
        TestNodeService.callPreviewAction(preview_code, 'orchestration', '#hide-app-preview');
    };
    
    // Ajax call for response of app/webrequest node.
    methods.callPreviewAction = function(preview, node_type, form_page){
        var intervalCounter = 0;
        clearInterval(workflowModal.previewCall);
        function clearLoader() {
            var loader = {orchestration: '#test-app-loader', webrequest: '#test-web-loader'}[node_type],
                testBtn = {orchestration: '.test-app-new-btn', webrequest: '.webrequest-btn'}[node_type];
            jQuery(testBtn).removeClass('disabled');
            jQuery(loader).addClass('hide');
        }
        workflowModal.previewCall = setInterval(function() {
            intervalCounter++;
            if (intervalCounter >= 10) {
                clearInterval(workflowModal.previewCall);
                clearLoader();
            }
            if(window.IS_WORKFLOW_CLIENT_RENDER) {
                if(node_type === 'orchestration') {
                    WorkflowLifecycleService.previewOrchAction(workflow_module, workflow_id, { preview_code: preview }).then(function(res) {
                        TestNodeService.previewSuccessResult(res, node_type, clearLoader);
                    }).catch(function() {
                        toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                        clearInterval(workflowModal.previewCall);
                        jQuery(form_page).trigger('click');
                        clearLoader();
                    })
                } else {
                    WorkflowLifecycleService.previewAppAction(workflow_module, workflow_id, { preview_code: preview }).then(function(res) {
                        TestNodeService.previewSuccessResult(res, node_type, clearLoader);
                    }).catch(function() {
                        toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                        clearInterval(workflowModal.previewCall);
                        jQuery(form_page).trigger('click');
                        clearLoader();
                    });
                }
            }
            else {
                var paths = ESM_UTILS.workspacePathArray(['admin', workflow_module + '_automators', workflow_id, 'app_action_response'], workflowModal);
                jQuery.ajax({
                    url: ItilUtil.createUrl.apply(this, paths),
                    type: 'post',
                    dataType: 'json',
                    data: { preview_code: preview },
                    success: function(res) {
                        TestNodeService.previewSuccessResult(res, node_type, clearLoader);
                    },
                    error: function() {
                        toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                        clearInterval(workflowModal.previewCall);
                        jQuery(form_page).trigger('click');
                        clearLoader();
                    }
                });
            }

        }, 3000);

         jQuery('#workflow-modal').off('.preview').on('hide.bs.modal.preview', function() {
            clearInterval(workflowModal.previewCall);
            jQuery('#workflow-modal').off('.preview');
        });
    };
    
    // Success message for webrequest/app node
    methods.previewSuccessResult = function(res, node_type, onComplete){
         if(node_type === 'webrequest'){
            if (res.resp_code == "found") {
                onComplete();
                jQuery('.response-form').removeClass('hide');
                jQuery('#workflow-modal').addClass('expand has-test-results');
                jQuery('.test-results-pane').show();
                clearInterval(workflowModal.previewCall);
                TestNodeService.populateWebreqData(res.data);
            }
         }
         else{
             if (res.resp_code == "found") {
                onComplete();
                jQuery('#test-app-preview').show();
                jQuery('#workflow-modal').addClass('expand has-test-results');
                jQuery('.test-results-pane').show();
                clearInterval(workflowModal.previewCall);

                var output = res.data.output;
                var output_data = {},
                    tbody = '';
                TestNodeService.constructOutputObj(output, output_data, '');

                var top_keys = ['meta.status_code', 'meta.status', 'meta.system_message']; // show these on top
                jQuery.each(top_keys, function(i, key) {
                    tbody += TestNodeService.constructOutputRow(key, output_data[key]);
                });

                jQuery.each(output_data, function(key, val) {
                    if (top_keys.indexOf(key) == -1) {
                        tbody += TestNodeService.constructOutputRow(key, val);
                    }
                });
                jQuery('#app-output-list').html("<table>" + tbody + "</table>");
            }
        }
    };
   
    // Populate webrequest response data in the table.
    methods.populateWebreqData = function(resp) {
        function populateTarget(target) {
            return '<div class="json-text-area txtarea_' + target + ' mb15">' +
                '<p class="json-header"><b>' + I18n.t("js_translations.workflow_parser.json") +
                '</b><span class="ficon-copy fsize-12 tooltip ml5" data-original-title="' + I18n.t('js_translations.common.copy')  + '">' +
                '</span></p><textarea readonly class="json-input json-input-' + target + '" rows="20"></textarea></div>'
        }

        function populateTargetValues(target, content) {
            var stringified_data = ItilUtil.jsonStringifyWrapper(content);
            if (stringified_data) {
                if (jQuery('.table_script_btns').hasClass('hide')) {
                    jQuery('.table_script_btns').removeClass('hide');
                }
                jQuery('.json-' + target + '-data').html(populateTarget(target));
                if(WF_UTILS.isValidJSON(stringified_data)) {
                  stringified_data = WF_UTILS.prettifyJSON(stringified_data);
                }
                jQuery('.json-input-' + target).val(stringified_data);
            }
        }

        function getStatusName(status_code){
          if(status_code >= 200 && status_code < 300)
            return 'success';
          else if(status_code >= 300 && status_code < 400)
            return 'completed_with_errors';
          else
            return 'failure';
        }
        jQuery('.test_status_code').text(I18n.t('js_translations.common.status') + ': ' + resp.response_status);
        jQuery('.test_status_code').addClass(getStatusName(resp.response_status));
      
        populateTargetValues('response', resp.response_body);
        populateTargetValues('headers', resp.response_headers);
        // Show structured view by triggering the button if it's visible
        const $showJsonInput = jQuery('#show-json-input');
        if ($showJsonInput.is(':visible')) $showJsonInput.trigger('click'); 
    };
   
    // Populate app node response
    methods.constructOutputObj = function(output, outputKeys, parent_key) {
        for (var key in output) {
            if (typeof output[key] != "object") {
                var key_name = parent_key == '' ? key : parent_key + '.' + key;
                outputKeys[key_name] = output[key];
            } else {
                TestNodeService.constructOutputObj(output[key], outputKeys, key);
            }
        }
    };

    methods.constructOutputRow = function(key, val) {
        return "<tr>" +
            "<td>" + key + "</td>" +
            "<td>" +
            "<div class='output-val'>" + (val === null ? 'null' : escapeHtml(val)) + "</div>" +
            "</td>" +
            "</tr>";
    };

    methods.interceptTestAppAction = function() {
        jQuery('.credential-input').removeClass('hide invisible');
        jQuery('.toggle-credential').addClass('hide');
        jQuery('input.credential-input').each(function() {
            WF_UTILS.setCredFieldRequiredStatus(jQuery(this));
        });
    };
   
    return methods;
})(jQuery);
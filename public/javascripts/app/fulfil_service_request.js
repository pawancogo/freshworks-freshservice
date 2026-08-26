/**
 * MODULE : Fulfil Service Request
 *
 * @author: Ruphaa Ganesh <ruphaa.ganesh@freshworks.com>
 */

/* Global ItilUtil, refreshRequestedItems, refreshCI */
!(function($) {
	/**
	 * FulfilServiceRequest Class
	 *
     * @param options {Object}
     * @constructor
     */
     window.FulfilServiceRequest = function(options) {
      this.strings = I18n.t("js_translations");
     	// Fulfil Assets Sidemodal
     	this.fulfilSidePanel = new sideModal();
      this.editSidePanel = new sideModal();

      this.selectedItemsObject = {};
      this.selectedQuantity = 0;

      // Edit fulfil Item values
      this.request_id = '';
      this.requested_asset_id = '';
      this.requested_item_id = '';
      this.itemStages = {
        "partially_fulfilled" : (options && options.partially_fulfilled_stage) || '',
        "fulfilled" : (options && options.fulfilled_stage) || ''
      };
      this.isDeptSearchEnabled = (options && options.department_search_enabled) || false;
      this.deleteAssetTitle = (options && options.delete_asset_title) || '';
      this.deleteAssetText = (options && options.delete_asset_text) || '';
      this.deleteAssetConsumablesText = (options && options.delete_asset_text_consumable) || '';
      this.deleteSoftwareTitle = (options && options.delete_software_title) || '';
      this.deleteSoftwareText = (options && options.delete_software_text) || '';

     	// DOM Variables
     	this.$container = $('body.ticket_details #original_request');
     	this.$requestedItemsParent = this.$container.find('#requested_items');
     	this.$parentFulfillSideModal = $('body .sideModal-wrapper.fulfill-assets-form');
      this.$selectedItemslink = $('.selected_items_link');
      this.$editFulfilledAssetSideModal = $('body .sideModal-wrapper.edit-fulfilled-assets-form');
     };

     FulfilServiceRequest.prototype = {

      reset: function() {
        this.selectedItemsObject = {};
        this.selectedQuantity = 0;
        this.enableDisableViewItemsLink();
      },

      // Threshold Quantity of Assets that are allowed to fulfil
      selectableQuantity: function() {
        return $('.selected_items_link').data('quantity');
      },

      isConsumable: function() {
        return $('.fulfil-items').data('consumable');
      },

     	init: function() {
        var self = this;
        this.detachEvents();

        $(document).on("pjax:start", function() {
          self.fulfilSidePanel.destroy('fulfill-assets-form');
          self.editSidePanel.destroy('edit-fulfilled-assets-form');
          self.detachEvents();
          self.reset();
        });

        this.reset();
     		this.attachEvents();
     	},


      attachEvents: function() {
        var self = this;

        $(document)
          .on('click.ff_service_request', '.fulfill_req .fl_item', this.openFulfilAssetsSideModal.bind(this));

        $(document)
          .on('click.ff_service_request', '.fulfil-items-details #fl-assign', this.assignSelectedAssetsToFulfil.bind(this));

        $(document)
          .on('click.ff_service_request', '.close-sideModal, .close-sideModal-btn', this.closeSideModal.bind(this));

        $(document)
          .on('click.ff_service_request', '#fulfill-items-assign', this.openFulfilAssetPropertiesPane.bind(this));

        $(document)
          .on('change.ff_service_request', '#fl_items_table .check_box_container input[type=checkbox]', this.selectParticularAssetFulfilPane.bind(this));

        // Link to open the Selected Items pane
        $(document)
          .on('click.ff_service_request', '#fulfill_selected_items_link', this.viewSelectedItemsPane.bind(this));

        $(document)
          .on('click.ff_service_request', '.ficon-minus', this.removeSelectedAsset.bind(this));

        // Clicking on the back icon in Selected Items pane
        $(document)
          .on('click.ff_service_request','.fulfill-heading.ficon-left_arrow_tail, .items-selected-heading.ficon-left_arrow_tail', this.backToFulfilItemsListPaneFromSelected.bind(this));

        $(document)
          .on('click.ff_service_request', '.fulfil-items-details #fl-back', this.backToPreviousPaneFromPropertiesPage.bind(this));

        // Edit fulfilled Assets  Flow
        $(document)
          .on('click.ff_service_request', '#edit-fulfilled-asset #fl-back', this.closeEditSideModal.bind(this));

        $(document)
          .on("click.ff_service_request","li.edit_requested_asset", this.openFulfilledAssetSideModal.bind(this));

        $(document)
          .on('click.ff_service_request', '#edit-fulfilled-asset #fl-assign', this.editFulfilledAsset.bind(this));

        // FORM SUBMIT - EDIT/NEW ASSET FULFILLMENT
        $(document)
          .on('submit.ff_service_request', '.fulfill-form-fields form', function(e) {
              e.preventDefault();
              return false;
          });

        // Fulfil Assets Delete Confirmation Flow
        $(document)
        .on('click.ff_service_request', '.cmdb_requests a.fulfill_delete_modal_open', this.openDeleteConfirmationModal.bind(this));
        
        // Fulfil Assets Delete without Confirmation Flow
          $(document)
          .on('click.ff_service_request','.cmdb_requests a.delete_cmdb_request', function(){
            self.deleteFulfilledAsset($(this).data('request-id'));
          })
        
        $(document).on('ajax:beforeSend', '.pjax-pagination a', function(evt, xhr, settings){
            var loading_target = evt.currentTarget.getAttribute("data-loading-target");

            if(loading_target) {
              self.$parentFulfillSideModal.find('.ci-loading.loading-box').show();
              self.$parentFulfillSideModal.find('#fl_item_list_table_scroll').hide();
            }
        }).on('ajax:success', '.pjax-pagination a', function(evt, data, status, xhr){
            var target_element = evt.currentTarget.getAttribute("data-element");

            $('#'+ target_element).html(data);
            self.$parentFulfillSideModal.find('.ci-loading.loading-box').hide();
            self.$parentFulfillSideModal.find('#fl_item_list_table_scroll').show();

            self.checkItemsSelectedOnload(self.$parentFulfillSideModal);
        });

        $(document)
          .on('input.ff_service_request', '#fulfil_search_filter', this.searchAllAssets.bind(this));

        $(document)
          .on('change.ff_service_request', '.fulfill-selected-quantity', this.changeConsumablesQuantity.bind(this));

        $(document)
          .on('click.ff_service_request', '#cmdb-request-container .cmdb_requests tr:last-child td:last-child .more-options-dropdown', this.addSpacingAtBottom.bind(this));

      },

      addSpacingAtBottom: function(e) {
        if($('#cmdb-request-container table.cmdb_requests tr').length <= 3) {
          $('#cmdb-request-container').css('overflow', 'visible');
        } 
        var $assetsDropdown = $(e.currentTarget).next('ul.assets_dropdown');
        var height = $assetsDropdown.get(0).getBoundingClientRect().height;
        $assetsDropdown.css('top', -(height + 5)+'px');
      },

      enableDisableViewItemsLink: function() {
        var selectedQty = this.selectedQuantity;
        $('body .sideModal-wrapper.fulfill-assets-form')
          .find('a#fulfill_selected_items_link, #fulfill-items-assign')
          .toggleClass('disabled', !selectedQty);
      },

      isQuantityValid: function(quantity, selectedQuantity) {
        return (selectedQuantity === quantity ? false : true);
      },

      updateQtyConsumableValue: function(parentID, qty) {
        var self= this;
        self.selectedItemsObject[parentID].find('input[type=number]').val(qty);
        return self.getSelectedQuantity();
      },

      validateQuantityValue: function(element, quantity){

        var self = this;
        var currentQty = Number($(element).val());
        var availableQty = Number($(element).data('available-quantity'));
        var parentID = $(element).closest('tr').data('item-id');

        var totalQty = self.updateQtyConsumableValue(parentID, currentQty);
        
        if (currentQty < 1) {      // if input quantity is less than 1, change it 1 itself

          $(element).val("1");
          currentQty = 1;
          totalQty = self.updateQtyConsumableValue(parentID, currentQty);

        } else if (currentQty > availableQty) { 
          
          $(element).val(availableQty);
          currentQty = Number($(element).val());
          totalQty = self.updateQtyConsumableValue(parentID, currentQty);
          
        }

        if( totalQty > quantity ){
          var qty = Math.abs((totalQty - currentQty) - quantity);
          $(element).val(qty);
        }

        self.selectedItemsObject[parentID].find('input[type=number]').val($(element).val());
      },

      // Changes the quantity displayed in the selected items link - enables or disables based on the condition
      setQuantityInSelectedViewLink: function(quantity) {
        var self = this;

        self.selectedQuantity = self.getSelectedQuantity();
        $('body .sideModal-wrapper.fulfill-assets-form').find('#itemQuantity').text(self.selectedQuantity+'/'+quantity);
        self.enableDisableViewItemsLink();
      },

      // Preselect the items that have been checked already
      checkItemsSelectedOnload: function($parent) {
        var self = this;
        var quantity = self.selectableQuantity();
        var $tableSelector = $parent.find("#items-select-container table#fl_items_table");

        if(self.selectedItemsObject && Object.keys(self.selectedItemsObject)) {
          $.each(self.selectedItemsObject, function(key, value) {
            $tableSelector.find("tr[data-item-id="+key+"] input[type=checkbox]").prop('checked', true).change();
            if(self.isConsumable()) {
              var ipQty = value.find('input[type=number]').val();
              $tableSelector.find("tr[data-item-id="+key+"] input[type=number]").val(ipQty).trigger('change');
            }
          });
        }
        if(!(this.isQuantityValid(quantity, self.selectedQuantity))) {
          $tableSelector.find('input[type=checkbox]:not(:checked)').attr('disabled','true');
          $tableSelector.find('input[type=checkbox]:checked').removeAttr('disabled');
        }
      },

      deleteFulfilledAsset: function(selected_requested_id){ 
        var self = this;
        privateApiAjax({
          url: API_V2_PATH + "/fulfill_service_request/"+selected_requested_id,
          type: 'DELETE',
          dataType: 'json',
          contentType: 'application/json',
          success: function(data) {
            (typeof self.fulfillAssetSidepanel !== "undefined") && self.fulfillAssetSidepanel.destroy('fulfill-assets-form');
            
            self.$parentFulfillSideModal = $('body .sideModal-wrapper.fulfill-assets-form');
            $('#ticket_original_req .itil_tabs_content').data('no-render', true);
            $('#sideModal-wrapper.fulfill-software-form').remove();

            refreshRequestedItem();
            refreshCI();
            $('.fulfil_delete_confirm_dialog#itil_confirm_dialog').find('.modal-header button.close').trigger('click');
          }
        });
      },

      // Method to fetch assets for fulfilling based on given asset type and product nam
      fetchSelectedAssetsFromAPI: function(url_params) {
        var self = this;
        $.ajax({
            url: '/cmdb/items/fetch_selected_ci_items?'+url_params,
            type: 'GET',
            dataType: 'json',
            success: function(response){
              // initializes the fulfil sidemodal with fetched assets
              $('#fulfill-items-modal').html(response.content);
              self.fulfilSidePanel.initialize('fulfill-assets-form');

              $('body .sideModal-wrapper.fulfill-assets-form').find('a#fulfill_selected_items_link').show();
              $('#fulfill-items-assign').addClass('disabled');
              $('.fulfill-assets-form .fulfill-heading').removeClass('hide ficon-left_arrow_tail');
              $('.fulfill-assets-form .items-selected-heading').addClass('hide')
            },
            error: function(){
              toastr.error(I18n.t("js_translations.common.something_went_wrong"));
            }
          });
      },

      // Fulfil the selected assets - updates the asset properties
      fulfilSelectedAssetsAPI: function(requestData) {
        var self = this;
        privateApiAjax({
            url: API_V2_PATH + "/fulfill_service_request",
            type: 'POST',
            data: requestData,
            dataType: 'json',
            contentType: 'application/json',
            success: function(data) {
              if(data.success){
                toastr.success(I18n.t("js_translations.catalog.items.fulfilled_asset_success_msg"))
              }
              else{
                toastr.error(I18n.t("js_translations.catalog.items.fulfilled_asset_error_msg"));
              }

              self.fulfilSidePanel.destroy('fulfill-assets-form');

              self.$parentFulfillSideModal = $('body .sideModal-wrapper.fulfill-assets-form');

              refreshRequestedItem(); // from ticket_details.js
              refreshCI(); // from ticket_details.js
            },
            error: function(){
              toastr.error(I18n.t("js_translations.catalog.items.fulfilled_asset_error_msg"));
            }
          });
      },

      // Edit the asset properties of the fulfilled asset
      editFulfilledAssetAPI: function(requestData) {
        var self = this;
        privateApiAjax({
          url: API_V2_PATH + "/fulfill_service_request",
          type: 'POST',
          data: requestData,
          dataType: 'json',
          contentType: 'application/json',
          success: function(data) {
            if(data.success){
              self.$editFulfilledAssetSideModal.find('.close-sideModal').trigger('click');
              toastr.success(I18n.t("js_translations.catalog.items.fulfilled_asset_update_success"));

              self.$parentFulfillSideModal = $('body .sideModal-wrapper.fulfill-assets-form');
              $('#ticket_original_req .itil_tabs_content').data('no-render', true);

              refreshRequestedItem();
              refreshCI();
            } 
            else{
              toastr.error(I18n.t("js_translations.catalog.items.fulfilled_asset_update_error"));
            }
            self.editSidePanel.destroy('edit-fulfilled-assets-form');
          },
          error: function(data){
            if(data.status == 403){
              toastr.error(I18n.t("js_translations.catalog.items.fulfilled_asset_update_access_denied"));
            }
            else{
              toastr.error(I18n.t("js_translations.catalog.items.fulfilled_asset_update_error"));
            }
          }
        });
      },

      // Fetch asset property details of a particular item
      fetchParticularAssetPropertiesEditAPI: function(requestID) {
        var self = this;
        privateApiAjax({
          url: API_V2_PATH + "/fulfill_service_request/"+requestID,
          type: 'GET',
          dataType: 'json',
          success: function(data) {
            // initialize the Edit fulfilled Asset Sidemodal
            self.editSidePanel.initialize('edit-fulfilled-assets-form');

            $('#edit-fulfilled-asset #fulfil_form_assign_heading').hide();
            $("#asset_asset_state").val(data.fulfilled_asset.asset_state).trigger('change');

            // If department search is enabled - initalization of select2 differs
            if(self.isDeptSearchEnabled) {
              $('#cmdb_config_item_department_id_edit')
                    .select2('data', {id:data.fulfilled_asset.department_id, name:data.fulfilled_asset.department_name});
            } else {
              $("#cmdb_config_item_department_id_edit")
                    .val(data.fulfilled_asset.department_id).trigger('change');
            }

            if(data.fulfilled_asset.user_id)
              $('#cmdb_config_item_user_id_update').select2('data', {id:data.fulfilled_asset.user_id, value:data.fulfilled_asset.user_name});
            
            // Prepopulate the modal with the Asset properties
            if($("#fl_department_new input[name='asset[department_id]'], #fl_department_edit input[name='asset[department_id]']").val()){
              $("#fl_used_by_new, #fl_used_by_edit").addClass('add_nested_used_by_fl');
            }

            $('#assigned_on_date_edit').datepicker('setDate',data.fulfilled_asset.assigned_on_date);
            $('#assigned_on_time_edit').timepicker('setTime',data.fulfilled_asset.assigned_on_time);
            $("#fulfill_stage_field_update").val(data.fulfilled_asset.stage).trigger('change');
            $("#requested_item_id").val(self.requested_item_id);
          }
        });
      },

      openFulfilAssetsSideModal: function(e) {
        var self = this;
        self.reset();

        var paramsObj = {
          ticketID:        $(e.currentTarget).data('ticket-id'),
          requestedItemID: $(e.currentTarget).data('requested-item-id'),
          productID:        $(e.currentTarget).data('product-id'),
          ciTypeID:       $(e.currentTarget).data('ci-type')
        }; 

        var url_params = self.constructURLParams(paramsObj);

        self.fetchSelectedAssetsFromAPI(url_params)
      },

      assignSelectedAssetsToFulfil: function(e) {
        var self = this;
        var $parentFulfillSideModal = $('body .sideModal-wrapper.fulfill-assets-form');
        e.preventDefault(); 

        var data = $parentFulfillSideModal.find('#asset-fulfill-form').serializeJSON();
        data["asset_ids"] = Object.keys($parentFulfillSideModal.find('.fulfil-items-details').data('selectedObjects')).join();  // Collects the ids from the selectedItems Object
        
        if(self.isConsumable()) {
          var quantity_hash = new Object();
          $.each(self.selectedItemsObject, function(key, value){
            quantity_hash[key] = Number($(value[0]).find('.fulfill-selected-quantity').val());
          });
          data["quantity"] = quantity_hash
        }
        var form_data = ItilUtil.protoJSONStringify(data);
        self.fulfilSelectedAssetsAPI(form_data);
      },

      openFulfilAssetPropertiesPane: function(e) {
        var self = this;
        var $parentContainer = $('body .sideModal-wrapper.fulfill-assets-form');

        $parentContainer.find('.fulfil-items-details').data('selectedObjects', self.selectedItemsObject);
        var $fulfilStageField = $parentContainer.find('#fulfill_stage_field');

        // If fulfilled quantity !== selected quantity -> mark the stage partially fulfilled else make it Fulfilled
        if(self.isQuantityValid(self.selectableQuantity(), self.getSelectedQuantity())) {
          $fulfilStageField.select2("val",self.itemStages["partially_fulfilled"]).trigger('change');
        }
        else{
          $fulfilStageField.select2("val",self.itemStages["fulfilled"]).trigger('change');
        }

        $('#fl-items-list .fulfil-items-list').fadeOut('fast', function(){
          $(this).hide();
          $parentContainer.find('.header-sideModal, .footer-sideModal').hide();
          $('.fulfil-items-details').show();
        });
      },

      closeSideModal: function(e) {
        var self = this;
        self.reset();
        $('body .sideModal-wrapper.fulfill-assets-form').find('.header-sideModal, .footer-sideModal').show();
      },

      selectParticularAssetFulfilPane: function(e) {
        var self = this;
        var $currentTarget = $(e.currentTarget);
        var quantity = self.selectableQuantity();
        var $tableSelector = $('body .sideModal-wrapper.fulfill-assets-form').find('#items-select-container table#fl_items_table');

        if ($currentTarget.prop("checked")) {
          selected_row = $currentTarget.parents('tr');

          if(self.isConsumable()){
            var $quantity_field = $(selected_row[0]).find('.fulfill-selected-quantity');
            $quantity_field.removeAttr('disabled');
            $quantity_field.val('1');
          }
          self.selectedItemsObject[$currentTarget.val()] = $currentTarget.closest('tr').clone(true);
          
          self.setQuantityInSelectedViewLink(quantity);

          if(!(self.isQuantityValid(quantity, self.getSelectedQuantity()))) {
            $tableSelector.find('input[type=checkbox]:not(:checked)').attr('disabled','true');
          }

        } else {
          if(self.isConsumable()){
            var $quantity_field = $(self.selectedItemsObject[$currentTarget.closest('tr').data('item-id')][0]).find('.fulfill-selected-quantity');
            $quantity_field.attr('disabled', 'true');
            $quantity_field.val('');
          }

          delete self.selectedItemsObject[$currentTarget.closest('tr').data('item-id')];
          $tableSelector.find('input[type=checkbox]').removeAttr('disabled');
          $tableSelector.find('.col-value input[data-available-quantity=], .col-value input[data-available-quantity=0]')
            .closest('tr').find('input[type=checkbox]')
            .attr('disabled', true);

          self.setQuantityInSelectedViewLink(quantity);
        }
      },

      viewSelectedItemsPane: function() {
        var self = this;
        $('#fl_item_list_table_scroll').fadeOut('fast', function(){
          $('.items-selected-heading').removeClass('hide').addClass('ficon-left_arrow_tail');
          $('.fulfill-heading, #fulfil_items_table_filter, #show_result_text').addClass('hide');

          var selectedItemsTable = $('#fl_selected_items_table tbody').html('');

          // Iterates the selected Item object and appends it in selected Items pane
          Object.values(self.selectedItemsObject || {}).each(function(item){
            selectedItemsTable.append(item);
          });

          $('#items-select-container .pagination, .hide-for-selected').hide();
          $('#fl_selected_items_table .fulfill-parent-checkbox').html('<div class="remove-item-parent"><a class="ficon-minus remove-item"></a></div>');
          $('#fl-selected-items-list').removeClass('hide');
         });
      },

      removeSelectedAsset: function(e) {
        var self = this;
        var dataItemID = $(e.currentTarget).closest('tr').data('item-id');
        var quantity = self.selectableQuantity();
        var $row = $('#fl_items_table').find("tr[data-item-id="+dataItemID+"]")
        $row.find('input[type=checkbox]').prop('checked', false)
        $row.find('.fulfill-selected-quantity').attr('disabled', 'true')
        $row.find('.fulfill-selected-quantity').val('')

        $('#fl_items_table').find("tr[data-item-id="+dataItemID+"]").find('input[type=checkbox]').prop('checked', false)

        delete self.selectedItemsObject[dataItemID];

        $(e.currentTarget).fadeOut('fast', function() {
          $(this).parents('tr').remove();

          if(self.getSelectedQuantity() === 0) {
            $('#empty_selected_items').show();
          }
        });

        self.setQuantityInSelectedViewLink(quantity);
        $('body .sideModal-wrapper.fulfill-assets-form').find('input[type=checkbox]').removeAttr('disabled');
      },

      backToFulfilItemsListPaneFromSelected: function() {
        $('.fulfill-heading').removeClass('hide').removeClass('ficon-left_arrow_tail');
        $('.items-selected-heading, #fl-selected-items-list').addClass('hide');
        $('#fulfil_items_table_filter, #show_result_text').removeClass('hide');
        $('#fl_item_list_table_scroll, #fulfill_selected_items_link, #items-select-container .pagination').show();
        $('#fulfil_search_filter').val('').trigger('input');
      },

      backToPreviousPaneFromPropertiesPage: function(e) {
        var self = this;
        $('.fulfil-items-details').fadeOut('fast', function(){
          $(this).hide();
          $('.fulfil-items').find('#fl-items-list .fulfil-items-list').show();
          $('body .sideModal-wrapper.fulfill-assets-form').find('.header-sideModal, .footer-sideModal').show();
        });
      },

      closeEditSideModal: function(e) {
        var self = this;

        self.$editFulfilledAssetSideModal.find('.close-sideModal').trigger('click');
      },

      openFulfilledAssetSideModal: function(e) {
        var self = this;
        var $el = $(e.currentTarget).closest('li.edit_requested_asset');

        self.request_id = $el.data('request-id');
        self.requested_asset_id = $el.closest('.rows').data('request-asset-id');
        self.requested_item_id = $el.data('request-item-id');
        self.fetchParticularAssetPropertiesEditAPI(self.request_id);
      },

      editFulfilledAsset: function(e) {
        var self = this;
        var fulfilled_asset_data = self.$editFulfilledAssetSideModal.find('#asset-fulfill-form').serializeJSON() || {};
        fulfilled_asset_data["asset_ids"] = self.requested_asset_id && self.requested_asset_id.toString();
        fulfilled_asset_data["update"] = true;
        var fulfilled_asset_form_data = ItilUtil.protoJSONStringify(fulfilled_asset_data);
        self.editFulfilledAssetAPI(fulfilled_asset_form_data);
      },

      openDeleteConfirmationModal: function(e) {
        e.preventDefault();
        var self = this;
        var $target = $(e.currentTarget);
        var isSoftware = $target.data('is-software');

        // Shows different message for different asset type (Hardware/Consumable)
        var displayAssetText = ($target.data('consumable')) ? 
                                  self.deleteAssetConsumablesText : self.deleteAssetText;
        var displaySoftwareText = self.deleteSoftwareText;

        var header = isSoftware
          ? self.deleteSoftwareTitle
          : self.deleteAssetTitle

        var content = isSoftware
          ? displaySoftwareText
          : displayAssetText
        
        // TODO [CLEANUP_CLASSIC_UI]: Remove width from the modal config below
        ItilUtil.createConfirmModal({
          'title'         : header,
          'backdrop'      : 'static',
          'submit-label'  : I18n.t('js_translations.catalog.items.fulfil_delete_confirm_label'),
          'close-label'   : I18n.t('js_translations.catalog.items.fulfil_delete_cancel_label'),
          'content'       : '<p>'+ content +'</p>',
          'width'         : '450',
          'classes'       : 'fulfil_delete_confirm_dialog modal-small',
          'confirmCallback': self.deleteFulfilledAsset.bind(this, $(e.currentTarget).data('request-id'))
        });
        $('.ticket_details').find('#itil_confirm_btn').data('request-id', $(e.currentTarget).data('request-id'));
      },

      // Method is used to build the url params based on the productID availability
      constructURLParams: function(data) {
        var url_params = "";

        if(data.productID) {
            url_params = "ticket_id="+data.ticketID+"&requested_item_id="+data.requestedItemID+"&fulfill_sr=true&ci_type="+data.ciTypeID+"&product_id="+data.productID;
          } else {
            url_params = "ticket_id="+data.ticketID+"&requested_item_id="+data.requestedItemID+"&fulfill_sr=true&ci_type="+data.ciTypeID;
          }

          return url_params;
      },


      searchAllAssetsAPI: function(data, searchData) {
          var self = this;
          var $itemContainer = $("#items-select-container");
          var $parentContainer = $('body .sideModal-wrapper.fulfill-assets-form');
          var requestData = {
            "iSortCol_0": "1",
            "sSortDir_0": "asc",
            "fulfill_sr": true,
            "sSearch": searchData.trim(),
            "ticket_id": data.ticketID,
            "ci_type": data.ciTypeID
          }
          $.ajax({
            type: "GET",
            url: data.url,

            beforeSend: function(){
                    self.enableDisableViewItemsLink();
                  },

            data:   requestData,
            success:  function(response){
                      $itemContainer.html(response);

                      self.checkItemsSelectedOnload($parentContainer);

                      // In search results - if a consumable item with 0 available quantity shows up - we disable it
                      $itemContainer.find('table#fl_items_table .col-value input[data-available-quantity=], .col-value input[data-available-quantity=0]')
                        .closest('tr').find('input[type=checkbox]')
                        .attr('disabled', true);


                      $parentContainer.find('#show_result_text').addClass('hide');
                      $parentContainer.find('#show_search_result_text').removeClass('hide');
                      $itemContainer.show();


                      if($("#fl_items_table tbody").find('tr:visible').hasClass('no-ci')){
                        $("#fl_items_table tbody").html("<tr class='no-ci' id='no_ci_data'><td colspan='4'><div class='no-assets'></div><div class='pagination-centered no-assets-text'><b>"+I18n.t('js_translations.catalog.items.no_assets_in_search')+"</b></div></td></tr>");
                      }
                    }
        });
      },

      
      fetchAllAssetsAPI: function(data) {
          var self = this;
          var urlParams = self.constructURLParams(data);
          var $itemContainer = $('#items-select-container');
          var $parentContainer = $('body .sideModal-wrapper.fulfill-assets-form');

          $.ajax({
              url: data.url+'?'+urlParams,
              type: 'GET',
              success: function(response){
                $parentContainer.find('#show_result_text').removeClass('hide');
                $parentContainer.find('#show_search_result_text').addClass('hide');
                
                $itemContainer.empty();
                $itemContainer.html(response);
                self.checkItemsSelectedOnload($parentContainer);
              },
            error: function(){
              toastr.error(I18n.t("js_translations.common.something_went_wrong"));
            }
          });
      },

      searchAllAssets: function(e) {
        var self = this;
        var searchData = $(e.currentTarget).val();
        var $flItemListEl = $('body .sideModal-wrapper.fulfill-assets-form').find('#fl-items-list');

        var paramsObj = {
          url       :  "/cmdb/items/fetch_selected_ci_items",
          ticketID  :  $flItemListEl.data('service-request-id'), 
          ciTypeID :  $flItemListEl.data('ci-type'),
          productID :  $flItemListEl.data('product-id'),
          requestedItemID : $flItemListEl.data('requested-item-id')
        }
        if(searchData && searchData.trim()!=="" && searchData.length > 2) {
          self.searchAllAssetsAPI(paramsObj, searchData);

        } else if(searchData.length < 1){
          self.fetchAllAssetsAPI(paramsObj);
        }
      },

      getSelectedQuantity: function(){
        var self = this;
        var selected_quantity = 0;
        if(self.selectedItemsObject){
          if(self.isConsumable()){
            $.each(self.selectedItemsObject, function(key, value) {
              selected_quantity += Number($(value[0]).find('.fulfill-selected-quantity').val());
            });
          }
          else{
            selected_quantity = Object.keys(self.selectedItemsObject).length
          }
        }

        return selected_quantity;
      },

      changeConsumablesQuantity: function(e) {
        var self = this;
        var quantity = $('.selected_items_link').data('quantity');
        var parentID = $(e.currentTarget).closest('tr').data('item-id');
        var $tableSelector = $('#items-select-container table#fl_items_table');
        var ipQty = $(e.currentTarget).val();

        self.validateQuantityValue($(e.currentTarget), quantity);
        self.setQuantityInSelectedViewLink(quantity);

        if(!(self.isQuantityValid(quantity, self.getSelectedQuantity()))) {
            $tableSelector.find('input[type=checkbox]:not(:checked)')
              .attr('disabled','true');

        } else {
          $tableSelector.find('input[type=checkbox]').removeAttr('disabled');
          $tableSelector.find('.col-value input[data-available-quantity=], .col-value input[data-available-quantity=0]')
            .closest('tr').find('input[type=checkbox]')
            .attr('disabled', true);
        }
      },

     	detachEvents: function() {
     		$(document).off('.ff_service_request');
     	}

    };

})(window.jQuery);
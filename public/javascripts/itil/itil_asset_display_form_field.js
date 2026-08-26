!(function($) {
    /**
     * @param  displayFieldList = Default field list that needs to be selected
     * @param  moduleName = ticket_fields | change_fields
     * @param  templateTranslations = translations
     */
    window.AssetDisplayFieldForm = function(options) {
        // args
        this._displayFieldList; // copy of displayFieldList
        this.displayFieldList = options.displayFieldList;
        this.moduleName = options.moduleName;
        this.readOnly = options.readOnly;
        this._moduleName = this.moduleName.replace('_fields', '');
        this.templateTranslations = options.templateTranslations;
        this.workspaceList = options.workspaceList;
        // constants
        this.constant = {
            DISPLAY_LIMIT: 5,
            MAX_COL_LIMIT: 10,
            LOCKED_FIELD: {
                name: true,
            },
            DROPDOWN: {
                MIN_SEACH_LEN: 3,
                LIMIT: 50,
            },
            API_PER_PAGE: 1000,
            TEMPLATE: {
                assetAssociationDisplayFieldList: HBSUtils.getTemplate('asset_association/asset_display_field')
            }
        };
        this.defaultFieldCount = 0;
        this._editMode = false;
        this._previewMode = false;
        this._fetchingAssetTypeFieldData = true;
        this.assetTypeFieldList = [];
        this.initSelectors();
        this.setPayloadData();
    }

    /**
     * Initially invoked function, fetches necessary data and applies data changes necessary for select2
     */
    AssetDisplayFieldForm.prototype.initialize = function() {
        this.refreshAdfTemplate();
        Promise.all([
            this.fetchAssetTypeFields(1, 'default_fields'),
            this.fetchAssetTypeFields(1, 'type_fields')
        ]).then(function() {
            this._fetchingAssetTypeFieldData = false;
            var displayFieldListMap = this.getDisplayFieldListMap();
            this.assetTypeFieldList = this.assetTypeFieldList.map(function(obj, i) {
                obj.index = i;
                obj.id = obj.type_field_id || obj.name;
                obj.text = obj.label;
                obj.selected = displayFieldListMap[obj.id] > -1;
                obj.ancestry ? obj.ancestry = obj.ancestry.join(' > ') : false;
                obj.selected ? this.displayFieldList[displayFieldListMap[obj.id]].index = i : null;
                return obj;
            }, this);
            this._displayFieldList = this.copyObj(this.displayFieldList);
            this.refreshAdfTemplate();
        }.bind(this));
    }

    /**
     * Integrate with asset fields API and serialize the fetched data
     * based on the no of fields returned type_fields_count meta subsequent calls are triggered
     * once all the data is retrieved the onComplete callback is triggered 
     */
    AssetDisplayFieldForm.prototype.fetchAssetTypeFields = function(page, fieldType) {
        var self = this;
        return new Promise(function(resolve) {
            privateApiAjax({
                url: API_V2_PATH + '/asset-type-fields?field_type='+ fieldType + '&per_page=' + self.constant.API_PER_PAGE + '&page=' + page,
                type: 'GET',
                success: function(data) {
                    if ( data.default_fields ) {
                        data.default_fields.forEach( function (field) {
                            field.ancestry = [self.templateTranslations.defaultFieldLabel];
                        });
                    }
                    self.assetTypeFieldList = self.assetTypeFieldList.concat(data.default_fields || data.type_fields);
                    if ( fieldType === 'default_fields' ) {
                        self.defaultFieldCount = data.default_fields.length;
                        resolve(true);
                    } else if ( fieldType === 'type_fields' && page === 1 && data.meta && data.meta.type_fields_count - (self.assetTypeFieldList.length - self.defaultFieldCount) > 0 ) {
                        var remainingRecordCount = data.meta.type_fields_count - (self.assetTypeFieldList.length - self.defaultFieldCount);
                        var remainingPages = parseInt((remainingRecordCount / self.constant.API_PER_PAGE) + (remainingRecordCount % self.constant.API_PER_PAGE > 0));
                        var promises = _.range(remainingPages).map(function() {
                            page++;
                            return self.fetchAssetTypeFields(page, fieldType);
                        });
                        Promise.all(promises).finally(resolve.bind(self, true));
                    } else {
                        resolve(true);
                    }
                },
                error: function() {
                    resolve(true);
                }
            });
        });
    }

    /**
     * @description Refreshes the asset display field template on load/refresh
     *              removes the main content and reattaches the updated content 
     * Add tooltip if the fields are more than the display limit
     */
    AssetDisplayFieldForm.prototype.refreshAdfTemplate = function() {
        var displayLimit = this.constant.DISPLAY_LIMIT;
        this.displayFieldList.sort(function (a,b) { return a.position - b.position });
        var templateStr = this.constant.TEMPLATE.assetAssociationDisplayFieldList({
            editMode: this._editMode,
            enableSearch: this.displayFieldList.length < this.constant.MAX_COL_LIMIT,
            moduleName: this.moduleName,
            fetchingAssetTypeFieldData: this._fetchingAssetTypeFieldData,
            lockedField: this.constant.LOCKED_FIELD,
            templateTranslations: this.templateTranslations,
            readOnly: this.readOnly,
            displayFieldList: this.displayFieldList,
            displayLimitOffset: this.displayFieldList.length - displayLimit,
            displayLimit,
        });
        this.selectors.mainCont.empty();
        this.selectors.mainCont.append(templateStr);
        this.displayFieldList.length > displayLimit && $('#adf_more_fields_' + this.moduleName).qtip({
            position: {
                my: 'top left',
                at: 'bottom right',
                viewport: $(window)
            },
            style: { 
                classes: 'ui-tooltip-adf-more-fields'
            },
            content: {
                text: this.displayFieldList.slice(displayLimit).map(function(f) { return f.label }).join('<br />'),
            }
        });
        this.initSelectors();
        this.initDropdownSelect();
        this.toggleDisplayFieldListSort();
        this.initEventListeners();
    }

    /**
     * Utility function to construct a map with display field list
     */
    AssetDisplayFieldForm.prototype.getDisplayFieldListMap = function() {
        var map = new Map();
        this.displayFieldList.forEach(function(field, i) {
            map[field.type_field_id || field.name] = i;
        });
        return map;
    }

    /**
     * Utility function to get payload data to be sent in form submit
     */
    AssetDisplayFieldForm.prototype.getPayloadData = function() {
        return this.displayFieldList.map(function(obj) {
            var resp = {
                position: obj.position
            };
            obj.type_field_id ? resp.type_field_id = obj.type_field_id : resp.name = obj.name;
            return resp;
        }).fs_toJSON();
    }
    
    /**
     * Utility function to set payload data to be sent in form submit
     */
    AssetDisplayFieldForm.prototype.setPayloadData = function() {
        this.selectors.assetAssociationConfigData.val(this.getPayloadData());
    }

    /**
     * Utility function invoked to enable / disable sort, the sort is enabled if item count > 2 since the first item is locked
     */
    AssetDisplayFieldForm.prototype.toggleDisplayFieldListSort = function() {
        if ( this.displayFieldList.length <= 2 ) {
            this.selectors.colDragCont.data('ui-sortable') && this.selectors.colDragCont.sortable('disable');
            return;
        }
        this.selectors.colDragCont.sortable({
            containment: 'parent', 
            tolerance: 'pointer',
            items: 'li:not(.unsortable)',
            placeholder: 'ui-state-highlight',
            stop: this.onUpdateDisplayFieldOrder.bind(this)
        }).parents('form');
    }
    
    /**
     * @param  {} obj -> Utility function to make a copy of the object passed
     */
    AssetDisplayFieldForm.prototype.copyObj = function(obj) {
        return JSON.parse(JSON.parse(ItilUtil.protoJSONStringify(obj)));
    }

    /**
     * Initializes all the necessary selectors
     */
    AssetDisplayFieldForm.prototype.initSelectors = function() {
        var mainCont = $("#asset_display_fields_" + this.moduleName);
        // selectors
        this.selectors = {
            // containers
            mainCont,
            colDragCont: mainCont.find('.adf-col-drag-cont'),
            selectedColCont: mainCont.find('.adf-sortable-cont'),
            // buttons
            previewBtn: mainCont.find('#adf_preview_btn'),  
            editBtn: mainCont.find('#adf_edit_btn'),
            cancelBtn: mainCont.find('#adf_cancel_btn'),
            submitBtn: mainCont.find('#adf_submit_btn'),
            // input, span
            searchAssetType: mainCont.find('.search-asset-type'),
            associateAnyAsset: $('#cmdb_other_assets_' + this._moduleName),
            assetAssociationConfigData: $('#asset_association_config_data_' + this.moduleName)
        };
    }

    /**
     * Initializes all the necessary event handlers
     */
    AssetDisplayFieldForm.prototype.initEventListeners = function() {
        this.selectors.editBtn.off('click').on('click', this.onEdit.bind(this));
        this.selectors.previewBtn.off('click').on('click', this.onPreview.bind(this));
        this.selectors.cancelBtn.off('click').on('click', this.onClose.bind(this));
        this.selectors.submitBtn.off('click').on('click', this.onSubmit.bind(this));
        this.selectors.searchAssetType.off('select2-selecting').on('select2-selecting', this.onAssetTypeFieldSelect.bind(this));
        this.selectors.selectedColCont.off('click').on('click', this.onAssetTypeFieldRemove.bind(this));
    }

    /**
     * Initializes the dropdown with select2
     */
    AssetDisplayFieldForm.prototype.initDropdownSelect = function() {
        if (!this._fetchingAssetTypeFieldData) {
            this.selectors.searchAssetType.select2('destroy').select2({
                multiple: true,
                dropdownOffset: true,
                maximumSelectionSize: 1,
                minimumInputLength: this.constant.DROPDOWN.MIN_SEACH_LEN,
                minimumResultsForSearch: Infinity,
                query: _.debounce(this.onQuery.bind(this), 300),
                data: this.assetTypeFieldList,
                dropdownCssClass: 'asset-type-fields-dropdown',
                formatInputTooShort: function (input, min) { return I18n.t("js_translations.enter_characters", {char_count: (min - input.length)}) },
                formatResult: function(data) {
                    return (
                        '<span class="asset-type-name">' + data.text + '</span>' +
                        '<div class="asset-type-category">' + data.ancestry + '</div>'
                    );
                }
            });
        }
    }

    AssetDisplayFieldForm.prototype.onEdit = function() {
        this._editMode = true;
        this.refreshAdfTemplate();
    }

    AssetDisplayFieldForm.prototype.onPreview = function() {
        var kwargs = {
            portalVersion: 'v1',
            moduleName: this._moduleName,
            querySelectors: {
                triggerBtn: $("#ticket-new-asso-asset-btn"),
                associateList: $("#ticket-new-associate-asset-list"),
                associatedListIds: $("#helpdesk-ticket-cmdb-item-ids")
            },
            parentContainer: 'body',
            tableOpts: {
                minColWidth: 150,
                colWidth: {
                    name: 200
                },
                fixedCol: {
                    name: 2
                }
            },
            translations: this.templateTranslations.assetAssociation,
            searchEnabled: this.selectors.associateAnyAsset.is(':checked'),
            previewMode: true,
            previewConfig: this.getPayloadData(),
            workspaceList: this.workspaceList,
            d42Url: window.D42_URL || ''
        };
        // Defaulting the portal version to v1 since v1 and v2 share the same template
        var assetAssociation = new AssetAssociate(kwargs);
        assetAssociation.initModal();
        assetAssociation.mainCont.find('.modal-header').append((
            '<div class="fs-banner info">   ' +
            '   <div class="banner-content">' +
            '      {{content}}              ' +
            '   </div>                      ' +
            '</div>'
        ).replace('{{content}}', I18n.t("js_translations.asset_associate.preview_banner")));
    }

    /**
     * Callback function triggered when user initiates a search
     */
    AssetDisplayFieldForm.prototype.onQuery = function(q) {
        var searchTerm = q.term,
            dropdownLimit = this.constant.DROPDOWN.LIMIT,
            page = q.page || 1,
            data = this.assetTypeFieldList.filter(this.onSearch.bind(this, searchTerm));
        q.callback({
            results: data.slice((page-1) * dropdownLimit, page * dropdownLimit),
            more: data.length >= page * dropdownLimit
        });
    }

    AssetDisplayFieldForm.prototype.onSearch = function(searchTerm, data) {
        if ( data.selected ) { return };
        searchTerm = searchTerm.trim().toLowerCase();
        return (
            data.label && data.label.toLowerCase().indexOf(searchTerm) > -1 ||
            (data.ancestry ? data.ancestry.toLowerCase().indexOf(searchTerm) > -1 : false)
        )
    }
    
    /**
     * @param e = newly selected object in dropdown
     * Overriding the default behaviour of select2 and pushing the object to the display fields, and manually closing the dropdown
     */
    AssetDisplayFieldForm.prototype.onAssetTypeFieldSelect = function(e) {
        e.preventDefault();
        e.stopPropagation();
        if (this.displayFieldList.find(function(field) { return field.name === e.object.id }) ||
            this.displayFieldList.length === this.constant.MAX_COL_LIMIT ) { return; }
        e.object.selected = true;
        e.object.position = this.displayFieldList.length + 1;
        this.displayFieldList.push(e.object);
        this.selectors.searchAssetType.data().select2.close();
        this.refreshAdfTemplate();
    }
    
    /**
     * @param e = removed object
     * called when the remove button is clicked, base condition to check if the field name is not name
     */
    AssetDisplayFieldForm.prototype.onAssetTypeFieldRemove = function(e) {
        var fieldName = e.target.dataset.fieldName;
        if ( fieldName && !this.constant.LOCKED_FIELD[fieldName] ) {
            this.displayFieldList = this.displayFieldList.filter(function(field) {
                if ( field.name === fieldName || field.type_field_id == fieldName ) {
                    this.assetTypeFieldList[field.index].selected = false;
                    return false;
                }
                return true;
            }, this);
            this.refreshAdfTemplate();
            this.onUpdateDisplayFieldOrder();
        }
    }

    /**
     * @called on event of drag, drop and remove
     * updates the position values in displayFieldList 
     */
    AssetDisplayFieldForm.prototype.onUpdateDisplayFieldOrder = function() {
        var position = 1;
        var displayFieldListMap = this.getDisplayFieldListMap();
        this.selectors.selectedColCont.children().each(function(_, child) {
            var fieldName = $(child).data().fieldName;
            this.displayFieldList[displayFieldListMap[fieldName]].position = position;
            position++;
        }.bind(this));
    }
    
    /**
     * @called on event of submit/cancel
     */
    AssetDisplayFieldForm.prototype.onClose = function() {
        this._editMode = false;
        this.displayFieldList = this.copyObj(this._displayFieldList);
        this.refreshAdfTemplate();
    }

    AssetDisplayFieldForm.prototype.onSubmit = function() {
        this._displayFieldList = this.copyObj(this.displayFieldList);
        this._editMode = false;
        this.setPayloadData();
        this.refreshAdfTemplate();
    }

})(window.jQuery);

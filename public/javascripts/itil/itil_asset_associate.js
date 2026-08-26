!(function($) {
    
    // window.sanitizeValue is for v1 portal and window.escapeHtml is for v2 portal, both functions have the same logic
    var escapeHtml = function(string) {
        if ( typeof string === 'string' ) {
            string = string.replace(/&lt;/g,'<').replace(/&gt;/g,'>').replace(/&amp;/g,'&');
        }
        return (window.sanitizeValue || window.escapeHtml)(string);
    }

    /**
     * @param portalVersion, API url and configuration changes based on Portal version, v1 | v2
     * @param moduleName, Module name
     * @param {
     *  triggerBtn: <jDom>, // button that triggers the modal
     *  associateList: <jDom>, // Associate List container
     *  associatedListIds: <jDom> // Associate List IDs for form submit
     * } querySelectors
     * @param parentContainer, Parent container were the modal to be appended to
     * @param {
     *   colWidth: { colName: <colWidth> }, If set, auto column width will not be adjusted
     *   minColWidth: '200', Minimum width to be set for a column, will not work if colWidth is present
     *   fixedCol: { colName: <colPosition> }
     * } tableOpts
     * @param {} translations
     * @param searchEnabled, If true search tab will be displayed
     * @param previewMode
     * @param previewConfig
     * @param workspaceList
     */
    window.AssetAssociate = function(kwargs) {
        // args
        this.portalVersion = kwargs.portalVersion;
        this.moduleName = kwargs.moduleName;
        this.querySelectors = kwargs.querySelectors;
        this.parentContainer = kwargs.parentContainer;
        this.tableOpts = kwargs.tableOpts;
        this.translations = kwargs.translations;
        this.searchEnabled = kwargs.searchEnabled;
        this.previewMode = kwargs.previewMode;
        this.previewConfig = kwargs.previewConfig;
        this.showD42View = kwargs.showD42View || false;
        this.requestorId = kwargs.requestorId;
        this.requestorName = kwargs.requestorName;
        this.d42Url = kwargs.d42Url || '';
        
        this.modalId = "asset-associate-modal";
        this.modalTemplate = HBSUtils.getTemplate("components/hbs_modal");
        this.template = HBSUtils.getTemplate("asset_association/" + (this.showD42View ? 'd42_associate_side_pane' : 'asset_associate_side_pane'));
        this.assetAssociatedListTemplate;
        this._viewMap = {
            "associate-my-assets-con": "my_assets",
            "my_assets": "associate-my-assets-con",
            "associate-search-assets": "search_assets",
            "search_assets": "associate-search-assets"
        };
        this.constant = {
            RECORDS_PER_PAGE: 30,
            OFFSET: 25,
            MIN_SEARCH_LENGTH: 1,
            PORTAL_URL: {
                v1: {
                    my_assets: "/support/" + this.moduleName + "s/get_requester_cis",
                    search_assets: "/support/" + this.moduleName + "s/get_all_cis"
                },
                v2: {
                    my_assets: "/support/v2/" + this.moduleName + "s/user_assets",
                    search_assets: "get_all_cis"
                }
            },
            PREVIEW_URL: {
                v1: {
                    my_assets: "/asset-associations/my-assets-preview",
                    search_assets: "/asset-associations/search-preview"
                }
            }
        }
        this.isRTL = $("html").attr("dir") === "rtl";
        this._workspaceList = kwargs.workspaceList;
        this._dataList = [];
        this._currentView = 'my_assets'; // my_assets || search_assets
        this._fetchingData;
        this._searchVal = '';
        this.tableMeta;
        this.mainCont;
        this.selectors;
        this.pageNavigated = false;
        if ( this.portalVersion === "v2" ) {
            $.fn.andSelf = $.fn.addBack; // since andSelf is deprecated and removed in jquery 3.0+ 
            this.assetAssociatedListTemplate = PARTIALS.new_ticket_asset;
            this.workspaceLogoTemplate = PARTIALS.workspace_logo;
        } else {
            this.assetAssociatedListTemplate = HBSUtils.getTemplate("asset_association/asset_associated_list");
            this.workspaceLogoTemplate = HBSUtils.getPartials("workspace")._logo;
            // edge condition for change in v2 portal
            if ( !this.workspaceLogoTemplate && typeof PARTIALS !== undefined ) {
                this.workspaceLogoTemplate = PARTIALS.workspace_logo;
            }
        }
        this.initialize();
    }
    
    /**
     * @main function, init starts from here
     */
    AssetAssociate.prototype.initialize = function() {
        this.d42SelectedInventory = {
            devices: [],
            assets: [],
            resources: [],
            services: []
        };
        this.initSelectors();
        this.querySelectors.triggerBtn && this.querySelectors.triggerBtn.on("click", this.initModal.bind(this));
    }

    /**
     * Selectors are initialized here
     * @called when selectors are re-initialized
     */
    AssetAssociate.prototype.initSelectors = function() {
        this.mainCont = $("#" + this.modalId);
        this.selectors = {
            associatedList: this.querySelectors.associateList,
            associatedListIds: this.querySelectors.associatedListIds,
            dtWrapper: ".dataTables_wrapper",
            checkBox: "input[type=checkbox]",
            selectAllCheckbox: "input[value=select_all]",
            associateMyAssetEmptyImg: $("#associte-my-asset-empty-img"),
            searchAssetEmptyImg: $("#associte-search-asset-empty-img"),
            searchImg: this.mainCont.find('#search-myassets-img'),
            searchBox: this.mainCont.find('.search-box input'),
            enterToSearchText: this.mainCont.find('.enter-to-search'),
            tabCont: $('#' + this._viewMap[this._currentView]),
            tabList: this.mainCont.find(".tablist button"),
            tabPanel: this.mainCont.find('.tabpanel'),
            closeBtn: this.mainCont.find(".close"),
            backBtn: this.mainCont.find('.back-btn'),
            cancelBtn: this.mainCont.find("#cancel_btn"),
            submitBtn: this.mainCont.find("#submit_btn")
        };
        this.selectors.tableLoader = this.selectors.tabCont.find('.table-loader');
    }

    /**
     * @called when the view is to be refreshed
     */
    AssetAssociate.prototype.initModal = function() {
        this._fetchingData = true;
        var modalTemplateOpts = {
            classes: "side-modal in " + this.portalVersion + "-portal" + (this.showD42View ? " d42-association-modal" : ""),
            modal_id: this.modalId,
            modal_title: this.translations.associate_asset,
            cancel_button_class: "btn",
            submit_button_class: "btn btn-primary",
            cancel_button_id: "cancel_btn",
            submit_button_id: "submit_btn",
            cancel_text: this.translations.cancel,
            submit_text: this.translations.associate,
            showModalContentWrap: this.portalVersion === 'v2',
            showBackdrop: this.portalVersion === "v1",
            showBackBtn: false,
            backButtonLabel: this.translations.back,
            ignoreFooter: this.showD42View,
            body_class: this.showD42View ? 'd42-modal-body' : ''
        };
        this.mainCont.remove();
        $(this.parentContainer).append(this.modalTemplate(modalTemplateOpts));
        this.initSelectors();
        this.tableOpts.containerWidth = this.mainCont.find('.tabpanel').width();
        this.refreshView();
        this.mainCont.toggleClass("hide", false);
        this.toggleSubmitBtn(true);
        this.translations.close_dialog && this.selectors.closeBtn.attr('aria-label', this.translations.close_dialog);
        this.mainCont.find(".modal-header h3").focus(); // initial focus for accessibility
        this.triggerEvent("SIDEMODALOPEN");
    }

    AssetAssociate.prototype.refreshView = function() {
        if(window.PortalUtil !== undefined) {
            window.PortalUtil.applyStringReplaceFix()
        }
        this._dataList = [];
        var selectedRecords = {};
        Object.keys(this.d42SelectedInventory).forEach(function(key) {
            selectedRecords[key] = this.d42SelectedInventory[key].map(function(item) {
                return item.id;
            });
        }.bind(this));
        var context = {
            is_search_enabled: this.searchEnabled,
            translations: this.translations,
            currentView: this._currentView,
            requestorId: window.USER_INFO ? USER_INFO.user_id : this.requestorId,
            requestorName: window.USER_INFO ? USER_INFO.full_name : this.requestorName,
            selectedDevices: JSON.stringify(selectedRecords.devices),
            selectedAssets: JSON.stringify(selectedRecords.assets),
            selectedResources: JSON.stringify(selectedRecords.resources),
            selectedServices: JSON.stringify(selectedRecords.services),
            d42Url: this.d42Url
        };
        this.mainCont.find('.loading-box').remove();
        this.mainCont.find('.modal-body').empty();
        this.mainCont.find('.modal-body').append(this.template(context));
        if(this.showD42View) {
            this.registerD42EventHandlers();
        }
        this.initSelectors();
        this.registerEventHandlers();
        this.tableMeta = this.getTableMeta();
        this.toggleTableLoader();
        this.refershDataView();
    }

    AssetAssociate.prototype.registerD42EventHandlers = function() {
        const messageListenerForRequestorPortal = (e) => {
            if (
                e.data.type === 'fs-vue-mfe-init' &&
                e.data.domElementSelectorId === '#requestor-portal-association'
            ) {
                // port message handler, uses arrow fn so `this` stays correct
                e.ports[0].onmessage = (msgEvent) => {
                    const action = msgEvent.data && msgEvent.data.action;
                    if (!action) return;

                    switch (action) {
                        case 'selectedRecords':
                            let selectedEntity = msgEvent.data.payload.entity === 'services' ? 'businessapps' : msgEvent.data.payload.entity;

                            this.fetchConfigItemsData(msgEvent.data.payload.ids, selectedEntity, (newRecords) => {
                                const mappedRecords = newRecords.map(el => {
                                    let selectedId = el.id;
                                    switch(selectedEntity) {
                                        case 'businessapps':
                                            selectedId = el.businessapp_id;
                                            break;
                                        case 'devices':
                                            selectedId = el.device_id;
                                            break;
                                        case 'assets':
                                            selectedId = el.asset_id;
                                    }
                                    return {
                                        id: selectedId,
                                        name: el.name
                                    };
                                });
                                this.d42SelectedInventory[msgEvent.data.payload.entity].push(...mappedRecords);
                                this.refreshAddedAssociatedListFromD42();
                                this.onCancel();
                            });
                            break;

                        case 'closeAssociationView':
                            this.onCancel();
                            break;
                    }
                };

                // remove listener after init
                window.removeEventListener('message', messageListenerForRequestorPortal);
            }
        };

        window.addEventListener('message', messageListenerForRequestorPortal);
    }


    
    /**
     * @param  {} forceRefresh, If present re-fetches data even after initialized
     */
    AssetAssociate.prototype.refershDataView = function(forceRefresh) {
        if ( !forceRefresh && this.tableMeta[this._currentView].initialized ) { return; }
        if ( this._currentView === 'search_assets' && this.selectors.searchBox.val().trim().length === 0 ) { return }
        this.tableMeta[this._currentView].initialized = true;
        forceRefresh && this.destroyTable();
        this.fetchInitialData().then(function(hasData) {
            if ( hasData ) {
                this.toggleEmptyData(true);
                this.initTable();
            } else {
                this.toggleEmptyData(false);
            }
            this.initSelectors();
            this.registerEventHandlers();
            this.toggleSubmitBtn(Object.keys(this.tableMeta[this._currentView].selectedRows).length === 0);
            this.toggleTableLoader();
            this.triggerEvent("SIDEMODALRENDERED");
        }.bind(this));
    }

    AssetAssociate.prototype.getUrlForView = function() {
        return (
            this.previewMode ? (API_V2_PATH + this.constant.PREVIEW_URL[this.portalVersion][this._currentView]) : 
            this.constant.PORTAL_URL[this.portalVersion][this._currentView]
        );
    }

    AssetAssociate.prototype.getWorkspace = function(id) {
        var workspace = this._workspaceList[id];
        workspace.preferences = {
            logo_id: workspace.logo_id || 2, // set default workspace logo_id
        };
        workspace.logo_cls = 'small-drop';
        return workspace;
    }

    AssetAssociate.prototype.fetchAssetData = function(onSuccess, onError) {
        this._fetchingData = true;
        this.toggleTableLoader();
        var idsToExclude = this.getPreSelectedRows('displayId'),
            payload = {
                page: this.tableMeta[this._currentView].page
            }, ajax = $.ajax;
        if ( payload.page === 1 ) {
            payload.include_meta = true;
        }
        if ( this._currentView === "search_assets" ) {
            payload.search_term = this.selectors.searchBox.val().trim();
        }
        if ( idsToExclude.length > 0 ) { 
            payload.display_ids_to_exclude = idsToExclude;
        }
        if ( this.previewMode ) {
            payload.asset_association_config = this.previewConfig;
            payload.module_name = this.moduleName;
            ajax = privateApiAjax;
        }
        return ajax({
            url: this.getUrlForView(),
            data: payload,
            headers: {
                Accept: 'application/json'
            },
            success: function(resp) {
                if ( resp.meta ) {
                    resp.iTotalRecords = resp.meta.total_count;
                    resp.iTotalDisplayRecords = resp.meta.total_count;
                    this.constant.RECORDS_PER_PAGE = resp.assets.length;
                    resp.meta.labels = resp.meta.labels.sort(function(a, b) {
                        return a.position - b.position;
                    });
                } else {
                    resp.iTotalRecords = this.tableMeta[this._currentView].total_count;
                    resp.iTotalDisplayRecords = this.tableMeta[this._currentView].total_count;
                }
                this._dataList = this._dataList.concat(resp.assets);
                onSuccess(resp);
            }.bind(this),
            error: function() {
                this._fetchingData = false;
                this.toggleTableLoader();
                onError && onError();
            }.bind(this)
        }).done(function() {
            this._fetchingData = false;
            this.toggleTableLoader();
        }.bind(this)).then(function (resp) {
            return resp.assets.length > 0;
        })
    }

    AssetAssociate.prototype.fetchConfigItemsData = function(ids, entity, onSuccess) {
        return $.ajax({
            url: '/api/_/itam/internal/config-items?' + entity + '=' + ids.join(','),
            type: 'GET',
            headers: {
                Accept: 'application/json'
            }
        }).done(function(resp) {
            onSuccess(resp[entity]);
        });
    }

    AssetAssociate.prototype.fetchInitialData = function() {
        this.toggleEmptyData(true);
        return this.fetchAssetData(function(resp) {
            this.tableMeta[this._currentView].labels = resp.meta.labels;
            this.tableMeta[this._currentView].total_count = resp.iTotalRecords;
            this.tableMeta[this._currentView].resp = resp;
            this.tableMeta[this._currentView].displayPagination = resp.iTotalRecords > this.constant.RECORDS_PER_PAGE;
        }.bind(this), function() {
            this.toggleEmptyData(false);
        }.bind(this));
    }

    // Utilites
    AssetAssociate.prototype.destroyTable = function() {
        var $dataTable = this.tableMeta[this._currentView].$dataTable;
        $dataTable && $dataTable.fnDestroy();
        this.tableMeta[this._currentView].$dataTable = null;
        $(this.tableMeta[this._currentView].id).empty();
    }

    AssetAssociate.prototype.getColWidth = function(colName) {
        if ( this.tableOpts.colWidth && this.tableOpts.colWidth[colName] ) { return this.tableOpts.colWidth[colName] + this.constant.OFFSET; };
        var colWidth = this.tableOpts.containerWidth / this.tableMeta[this._currentView].labels.length;
        return colWidth > this.tableOpts.minColWidth ? colWidth + this.constant.OFFSET : this.tableOpts.minColWidth + this.constant.OFFSET;
    }

    AssetAssociate.prototype.getPreSelectedRows = function(attr) {
        return this.selectors.associatedList.children().map(function(i, e) {
            return $(e).data()[attr];
        }.bind(this)).toArray();
    }

    AssetAssociate.prototype.triggerEvent = function(eventType) {
        if ( this.portalVersion === "v2" ) {
            triggerFSEvent({
                event: FSEVENTS[eventType],
                element: document
            });
        }
    }

    AssetAssociate.prototype.getTableMeta = function() {
        return {
            my_assets: {
                id: "#associate-myasset-table",
                labels: [],
                page: 1,
                total_count: 0,
                resp: [],
                selectedRows: {},
                $dataTable: null,
                displayPagination: false,
                initialized: false
            },
            search_assets: {
                id: "#associate-searchasset-table",
                labels: [],
                page: 1,
                total_count: 0,
                resp: [],
                selectedRows: {},
                $dataTable: null,
                displayPagination: false,
                initialized: false
            }
        }
    }

    AssetAssociate.prototype.getColumnList = function() {
        var colList = [];

        colList.push({
            searchable: false,
            bSortable: false,
            sTitle: "<input type='checkbox' value='select_all' aria-label='" + this.translations.select_all + "'>",
            sWidth: "42px",
            defaultContent: "",
            sClass: "checkbox_col fixed-col",
            sDefaultContent: "dt-body-center",
            fnRender: function (row_data){
                var checked = this.tableMeta[this._currentView].selectedRows[row_data.aData.display_id] || this.selectors.tabCont.find(this.selectors.selectAllCheckbox).is(':checked');
                return "<input type='checkbox' aria-label='" + escapeHtml(row_data.aData.name) + "' value='" + row_data.aData.display_id + "'" + (checked ? "checked" : "") + ">";
            }.bind(this)
        });
        
        this.tableMeta[this._currentView].labels.forEach(function(_obj) {
            var fixedCol = this.tableOpts.fixedCol[_obj.name];
            [_obj].concat(_obj.nested_fields).forEach(function(obj) {
                obj && colList.push({
                    bVisible: true,
                    bSortable: false,
                    sTitle: "<div class='rCell text-ellipsis' title='" + escapeHtml(obj.label) + "'>" + obj.label + "</div>",
                    sWidth: this.getColWidth(obj.name) + 'px',
                    sName: obj.name,
                    sClass: fixedCol ? "fixed-col" : "",
                    sDefaultContent: "",
                    fnRender: function (row_data) {
                        if ( obj.name === "workspace_id" ) {
                            return this.workspaceLogoTemplate(this.getWorkspace(row_data.aData[obj.name]));
                        }
                        var colVal = row_data.aData[obj.name] ? escapeHtml(row_data.aData[obj.name]) : "",
                            title = this.portalVersion === "v2" ? "" : "title='" + colVal + "'";
                        return "<div class='rCell text-ellipsis'" + title + ">" + colVal + "</div>";
                    }.bind(this)
                });
            }, this);
        }, this);

        return colList;
    }

    AssetAssociate.prototype.getAssetListMap = function() {
        var assetListMap = {};
        this._dataList.forEach(function(asset) {
            assetListMap[asset.display_id] = {
                id: asset.id,
                name: asset.name,
                tag: asset.asset_tag,
                type: asset.asset_type,
                displayId: asset.display_id
            };
        });
        return assetListMap;
    }

    AssetAssociate.prototype.updateCellTooltip = function() {
        var $dt = $(this.tableMeta[this._currentView].id + "_wrapper");
        if ( !$dt ) { return };
        $dt.find('th,td').each(function(_, cell) {
            var $ele = $(cell).find('.rCell');
            if( $ele.length && $ele[0].scrollWidth > $ele[0].offsetWidth ) {
                FsTooltip({
                    targetParent: cell,
                    targetSelector: '.rCell',
                    tooltipTop: 25,
                    tooltipText: escapeHtml($ele.text()),
                    appendTo: '#asset-associate-modal'
                });
            }
        })
    }

    AssetAssociate.prototype.updateFixedColPositions = function() {
        var posDir = this.isRTL ? 'right' : 'left';
        var dt = this.tableMeta[this._currentView].$dataTable;
        if ( !dt )  { return };
        var s = dt.fnSettings();
        var tablePos = s.nTable.getBoundingClientRect()[posDir] + s.nTable.parentElement.scrollLeft;
        Object.keys(this.tableOpts.fixedCol).forEach(function(col) {
            var colNo = this.tableOpts.fixedCol[col];
            var cell = $(s.nTable).find('th:nth-child(' + colNo + ')');
            if ( cell && cell.length > 0) {
                var colPos = Math.abs(cell[0].getBoundingClientRect()[posDir] - tablePos) + 'px';
                $(s.nTHead).find('th:nth-child(' + colNo + ')').css(posDir, colPos);
                $(s.nTable).find('th:nth-child(' + colNo + '), td:nth-child(' + colNo + ')').css(posDir, colPos);
            };
        }, this);
    }

    AssetAssociate.prototype.updateAssociatedListIds = function() {
        this.selectors.associatedListIds.val(this.getPreSelectedRows('assetId').join(','));
    }

    AssetAssociate.prototype.updateD42AssociatedListIds = function() {
        Object.entries(this.d42SelectedInventory).forEach(function([key, valueArray]) {
            $('input#helpdesk-ticket-cmdb-' + key).val(valueArray.map(el => el.id).join(','))
        });
    }

    AssetAssociate.prototype.refreshAddedAssociatedListFromD42  = function() {
        this.selectors.associatedList.children().remove();
        assetList = [];
        Object.entries(this.d42SelectedInventory).forEach(function([key, valueArray]) {
            valueArray.forEach(function(val) {
                assetList.push({
                    id: val.id,
                    displayId: val.id + "_" + key,
                    name: val.name,
                });
            });
        });
        var assetListHtml = this.assetAssociatedListTemplate({
            asset: assetList,
            portalVersion: this.portalVersion
        });
        this.selectors.associatedList.append(assetListHtml);
        this.updateD42AssociatedListIds();
    }

    AssetAssociate.prototype.refreshAddedAssociatedList = function() {
        var assetList = [], assetListMap = this.getAssetListMap(), selectedRows = this.tableMeta[this._currentView].selectedRows;
        Object.keys(selectedRows).forEach(function(display_id) {
            selectedRows[display_id] && assetList.push(assetListMap[display_id]);
        });
        var assetListHtml = this.assetAssociatedListTemplate({
            asset: assetList,
            portalVersion: this.portalVersion
        });
        this.selectors.associatedList.append(assetListHtml);
        this.updateAssociatedListIds();
    }

    AssetAssociate.prototype.initTable = function() {
        this.togglePagination(false);
        var columnList = this.getColumnList();
        this.tableMeta[this._currentView].$dataTable = $(this.tableMeta[this._currentView].id).dataTable({
            bFilter: false,
            bLengthChange: false,
            bInfo: false,
            bDestroy: true,
            bScrollCollapse: false,
            sPaginationType: "ellipses",
            bPaginate: true,
            bServerSide: true,
            processing: false,
            bAutoWidth: false,
            asStripeClasses: [""],
            bProcessing: false,
            iDisplayLength: this.constant.RECORDS_PER_PAGE,
            sAjaxSource: this.getUrlForView(),
            sAjaxDataProp: "assets",
            aoColumns: columnList,
            fnServerData: function(sSource, data, fnCallback, oSettings) {
                var page = (oSettings._iDisplayStart / oSettings._iDisplayLength) + 1;
                if ( page === 1 ) {
                    fnCallback(this.tableMeta[this._currentView].resp);
                    return;
                }
                this.pageNavigated = true;
                this.tableMeta[this._currentView].page = page;
                oSettings.jqXHR = this.fetchAssetData(function(resp) {
                    this.togglePagination(true);
                    fnCallback(resp);
                }.bind(this));
            }.bind(this),
            fnDrawCallback: function() {
                if ( this.portalVersion === "v2" ) {
                    // accessibility support for pagination
                    var paginationCont = this.selectors.tabCont.find('.dataTables_paginate'),
                        currentPage = paginationCont.find('span.current');
                    paginationCont.find('.paginate_button').attr('href', 'javascript:void(0);');
                    paginationCont.find('.paginate_button.paginate_number').each(function(i, ele) {
                        var $ele = $(ele);
                        $ele.attr('aria-label', this.translations.page + $ele.text());
                    }.bind(this));
                    currentPage.attr({
                        'tabindex': 0,
                        'role': 'link',
                        'aria-label': this.translations.current + currentPage.text()
                    });
                    paginationCont.find('.paginate_button.prev_page').attr('aria-label', this.translations.previous);
                    paginationCont.find('.paginate_button.next_page').attr('aria-label', this.translations.next);
                    this.mainCont.find('.toolbar_pagination_full a').attr('tabindex', 0);
                    
                    // accessibility support for table
                    $('.dataTable tbody').attr('role', null); // remove role=alert since the labels are visible
                    $('.dataTable th').attr('tabindex', null); // since we don't need to do cell navigation
                    this.pageNavigated && this.selectors.tabCont.find(this.selectors.selectAllCheckbox).focus();
                    $(this.selectors.dtWrapper).scrollTop(0);

                    this.updateCellTooltip();
                } 
                this.updateFixedColPositions();
                this.registerTableScrollEvent();
            }.bind(this)
        });
        this.tableMeta[this._currentView].$dataTable.on('page.dt', function() {
            this.selectors.tabCont.find(this.selectors.checkBox).prop('checked', false);
            this.selectors.tabCont.find(this.selectors.selectAllCheckbox).prop('checked', false);
        }.bind(this));
        if ( !this.tableMeta[this._currentView].displayPagination ) {
            this.selectors.tabCont.find('.dataTables_paginate').hide();
        }
        $(this.selectors.dtWrapper).toggleClass('with-pagination', this.tableMeta[this._currentView].displayPagination);
        $(this.selectors.dtWrapper).find('.toolbar').removeClass('toolbar').addClass('custom-toolbar');
        $(this.tableMeta[this._currentView].id + '_processing').hide();
        this.tableMeta[this._currentView].$dataTable.fnDraw();
    }

    // Togglers
    AssetAssociate.prototype.toggleSubmitBtn = function(disabled) {
        this.selectors.submitBtn.toggleClass("disabled", disabled || this.previewMode);
    }

    AssetAssociate.prototype.togglePagination = function(toggle) {
        var paginationCont = this.selectors.tabCont.find(".dataTables_paginate, .table_top_paging");
        toggle ? paginationCont.show() : paginationCont.hide();
    }

    /**
     * @description
     * We are showing the shimmer loader for the first page, for other pages an inline blue loader is shown.
     */
    AssetAssociate.prototype.toggleTableLoader = function() {
        if ( this._currentView === "my_assets" ) {
            this.selectors.tableLoader.toggleClass('loading', this._fetchingData && this.tableMeta[this._currentView].page === 1);
            $(this.selectors.dtWrapper).toggleClass('is-loading', this._fetchingData && !(this.tableMeta[this._currentView].page === 1));
        } else if ( this._currentView === "search_assets" ) {
            $(this.selectors.dtWrapper).toggleClass('is-loading', this._fetchingData);
            this.selectors.tableLoader.toggleClass('is-loading', this._fetchingData && !$(this.selectors.dtWrapper).length);
        }
    }

    AssetAssociate.prototype.toggleSearchImg = function(hide) {
        this.selectors.searchImg.toggleClass('hide', hide);
    }

    AssetAssociate.prototype.toggleEmptyData = function(hide) {
        switch(this._currentView) {
            case "my_assets": this.selectors.associateMyAssetEmptyImg.toggleClass('hide', hide);
            case "search_assets": this.selectors.searchAssetEmptyImg.toggleClass('hide', hide);
        }
    }

    // Event handlers
    AssetAssociate.prototype.registerEventHandlers = function() {
        $(document).off('change.assetAssociateCheckbox').on('change.assetAssociateCheckbox', this.selectors.checkBox, this.onCheckboxChange.bind(this));
        this.selectors.tabList.off('click').on('click', this.onTabChange.bind(this));
        this.selectors.searchBox.off('keyup').on('keyup', this.onSearch.bind(this));
        this.selectors.associatedList.off('click').on('click', this.onDeleteAssociation.bind(this));
        this.selectors.submitBtn.off('click').on('click', this.onSubmit.bind(this));
        this.selectors.backBtn.off('click').on('click', this.onCancel.bind(this));
        this.selectors.cancelBtn.off('click').on('click', this.onCancel.bind(this));
        this.selectors.closeBtn.off('click').on('click', this.onCancel.bind(this));
        this.portalVersion === "v2" && this.registerPortalV2Events();
    }
    
    AssetAssociate.prototype.registerPortalV2Events = function() {
        $(document).off('keydown.associateAsset').on('keydown.associateAsset', function(e) {
            e.keyCode === 27 && this.onCancel();
            this.onTabFocus(e);
        }.bind(this));
        this.mainCont.off('click').on('click', function(e) {
            e.target.classList.contains('side-modal') && this.onCancel(); // capture click events outside modal
        }.bind(this));
    }

    AssetAssociate.prototype.onCheckboxChange = function(e) {
        e = e.target;
        var selectedCount = this.selectors.tabCont.find(this.selectors.checkBox + ':checked').length;
        if ( e.value === "select_all" ) {
            this.selectors.tabCont.find(this.selectors.checkBox).prop('checked', e.checked);
            this.selectors.tabCont.find(this.selectors.checkBox).each(function(_, row) {
                if ( row.value == "select_all" ) { return; }
                this.tableMeta[this._currentView].selectedRows[row.value] = e.checked;
            }.bind(this));
            selectedCount = e.checked ? selectedCount : 0; 
        } else {
            this.selectors.tabCont.find(this.selectors.selectAllCheckbox).prop('indeterminate', selectedCount > 0);
            this.selectors.tabCont.find(this.selectors.selectAllCheckbox).prop('checked', selectedCount > 0);
            this.tableMeta[this._currentView].selectedRows[e.value] = e.checked;
        }
        this.toggleSubmitBtn(selectedCount === 0);
    }

    AssetAssociate.prototype.registerTableScrollEvent = function() {
        var $dtBody = $(this.selectors.dtWrapper);
        $dtBody.toggleClass('vScrollable', $dtBody[0].scrollHeight > $dtBody[0].clientHeight);
        $dtBody.off('scroll.dtScrollEvent').on('scroll.dtScrollEvent', function(e) {
            this.mainCont.find('table').toggleClass('scrolling', e.target.scrollLeft > 0);
        }.bind(this));
    }

    AssetAssociate.prototype.onTabChange = function(e) {
        if ( this._fetchingData ) { return };
        var targetId = $(e.target).data().target;
        if ( this._currentView === this._viewMap[targetId] ) { return };
        this._currentView = this._viewMap[targetId];
        this._searchVal = ''; // Reset previous search value on tab change/close 
        this.refreshView();
        this.toggleSearchImg(!this._currentView === "search_assets"); // display search image for search tab;
        this._currentView === "search_assets" && this.selectors.searchBox.focus();
    }

    AssetAssociate.prototype.onSearch = function(e) {
        var searchVal = e.target.value.trim();
        var minSearchLen = this.constant.MIN_SEARCH_LENGTH;
        if ( (e.key === 'Enter' || e.keyCode === 13) && searchVal.length > minSearchLen && this._searchVal !== searchVal ) {
            this._searchVal = searchVal;
            this.tableMeta[this._currentView].page = 1;
            this.tableMeta[this._currentView].selectedRows = {};
            this.selectors.enterToSearchText.toggleClass('hide', true);
            this.toggleSearchImg(true);
            this.refershDataView(true);
        } else {
            this.selectors.enterToSearchText.toggleClass('hide', searchVal.length <= minSearchLen || this._searchVal === searchVal);
        }
        if ( searchVal.length === 0 ) {
            this._searchVal = '';
            this.tableMeta[this._currentView].page = 1;
            this.tableMeta[this._currentView].selectedRows = {};
            this.destroyTable();
            this.toggleEmptyData(true);
            this.toggleSearchImg(false);
            this.toggleSubmitBtn(true);
        }
    }

    AssetAssociate.prototype.onDeleteAssociation = function(e) {
        var targetEle = $(e.target);
        if ( !targetEle.hasClass('delete_btn') ) { return };

        var parentEle = targetEle.parents('[data-display-id]');
        var displayId = parentEle.data().displayId;

        if(displayId && parentEle.remove()) {
            if(this.showD42View) {
                var inventoryItemDetail = displayId.split('_');
                var inventoryId = inventoryItemDetail[0];
                var inventoryCategory = inventoryItemDetail[1];

                this.d42SelectedInventory[inventoryCategory] = this.d42SelectedInventory[inventoryCategory].filter(elm => String(elm.id) !== String(inventoryId));
                this.updateD42AssociatedListIds();
            } else {
                this.updateAssociatedListIds();
            }
        }
    }
    /**
     * @param e keydown event
     * @description Creating a focus trap loop for tab / tab + shift combination, for focus selection within the modal.
     */
    AssetAssociate.prototype.onTabFocus = function(e) {
        if ( e.key === "Tab" || e.keyCode === 9 ) {
            if ( e.shiftKey ) {
                if ( document.activeElement === this.selectors.tabList[0] ) { // if the first tab is focused on go-back we're focusing on the close button 
                    this.selectors.closeBtn.focus(); e.preventDefault();
                } else if ( document.activeElement === this.selectors.closeBtn[0] ) { // if the close button is focused on go-back we're focusing on the submit button
                    this.selectors.submitBtn.focus(); e.preventDefault();
                }
            } else if ( !e.shiftKey ) {
                if ( document.activeElement === this.selectors.submitBtn[0] ) { // if the submit button is focused, we are going to the close button
                    this.selectors.closeBtn.focus(); e.preventDefault();
                } else if ( document.activeElement === this.selectors.closeBtn[0] ) {
                    this.selectors.tabList.first().focus(); e.preventDefault();
                }
            }
        }
    }

    AssetAssociate.prototype.onSubmit = function() {
        if ( this.previewMode ) { return };
        var checkedCount = 0;
        Object.values(this.tableMeta[this._currentView].selectedRows || {}).forEach(function(checked) {
            checked && checkedCount++;
        });
        if ( checkedCount === 0 ) {
            return;
        }
        this.refreshAddedAssociatedList();
        this.onCancel();
    }

    AssetAssociate.prototype.onCancel = function() {

        if(this.showD42View) {
            if(window.PortalUtil !== undefined) {
                window.PortalUtil.resetStringReplaceFix();
            }
        }

        $('.modal-backdrop').remove();
        this.mainCont.remove();
        Object.values(this._viewMap || {}).map(function(view) {
            this.tableMeta[view] ? this.tableMeta[view].initialized = false : null;
        }, this);
        this._currentView = 'my_assets';
        if ( this.portalVersion === "v2" ) {
            this.querySelectors.triggerBtn.focus();
        }
        this.triggerEvent("SIDEMODALCLOSED");
    }
    
    /**
     * @static function
     */
     AssetAssociate.closeModal = function(modalId) {
        $('.modal-backdrop').remove();
        $(modalId).remove();
    }
})(window.jQuery);
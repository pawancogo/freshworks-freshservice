var srchVal,err_msg;
var samListSortByMap = {
    "name": "name",
    "status_id": "status_id",
    "category_id": "category",
    "installation_count": "installation_count",
    "manufacturer_id": "manufacturer"
};

var applicationsList = createReactClass({
    getInitialState: function() {
        globals = {
            order_By: "name",
            order_Type: "asc",
            page: 1,
            perPage: 50,
            filterParam: "all",
            searchTerm: null
        };
        sam_fetch_call = null;
        return {
            sizePerPage: globals.perPage,
            data: [],
            totalDataSize: 0,
            currentPage: 1,
            selected: [],
            paginationText: "",
            disablePrev: true,
            disableNext: true,
            isDataFetched: false,
            enableSort: true,
            enableBulkUpdate: false,
            enableCheckbox: true,
            searchTermFilter: null,
            showInvalidJson: false,
            showFeedbackBox: false,
            showFeedbackThanks: false,
            showFeedbackBoxSend: false,
            feedbackMsg: ""
            // morePages: false,
            // showSelectAll: false
        };
    },
    componentDidMount: function() {
        this.getApplications(globals.page,globals.order_Type,globals.order_By,globals.perPage,globals.filterParam,globals.searchTerm);
        this.initialiseSelect2Components();
    },
    getApplications: function(pageNo,orderType,orderBy,perPage,filterParam,searchParam) {
        this.startLoading();
        var that = this;
        var setParams = {
            per_page: 50,
            page: pageNo,
            order_type: orderType,
            order_by: samListSortByMap[orderBy]
        };
        if(filterParam != "all"){
            setParams.filter = filterParam;
        }
        if(searchParam !== null){
            setParams.search_term = searchParam;
        }
        if(this.sam_fetch_call){
            cancel("Cancel previous call");
        }
        this.sam_fetch_call = axios({
            method: "GET",
            // url: "http://localhost.freshservice-dev.com:3007/api/_/applications",
            url: "/api/_/applications",
            dataType: "application/json",
            params: setParams,
            cancelToken: new CancelToken(
                function executor(c) {
                    cancel = c;
                }
            )
        })
            .then(function(response) {
                jQuery("#SAM_page_loader").hide();
                jQuery("#SAM_list").show();
                that.setState({
                    data: response.data.applications,
                    currentPage: pageNo,
                    sizePerPage: perPage,
                    totalDataSize: response.headers["x-total-count"],
                    paginationText: ((response.headers["x-total-count"] > 0) ? ((perPage*(pageNo-1))+1) : 0)+" - "+((perPage*pageNo) > response.headers["x-total-count"] ? response.headers["x-total-count"] : (perPage*pageNo))+" "+translationProps.showing_of+" "+response.headers["x-total-count"],
                    disablePrev: pageNo == 1 ? true : false,
                    disableNext: (perPage*(pageNo)) >= (response.headers["x-total-count"]) ? true : false,
                    isDataFetched: true,
                    activeFilter: filterParam,
                    selected: [],
                    enableBulkUpdate : false,
                    searchTermFilter : searchParam,
                    enableSort : ((searchParam !== null || (response.data.applications.length === 0)) ? false : true),
                    enableCheckbox : (that.props.edit_permission && response.data.applications.length>0) ? true : false
                    // morePages: ((response.headers["x-total-count"] > 50) ? true : false)
                });
                globals.order_Type = orderType;
                globals.order_By = orderBy;
                globals.page = pageNo;
                globals.filterParam = filterParam;
                globals.searchTerm = searchParam;

                if(response.headers["x-total-count"] > 50){
                    jQuery(".react-bs-table-pagination").show();
                }
                if(response.data.applications.length === 0 && pageNo > 1){
                    that.getApplications(pageNo-1,globals.order_Type,globals.order_By,globals.perPage,globals.filterParam,globals.searchTerm);
                }
            })
            .catch(function(error) {
                handleErrors(error,"#SAM_list","#cmdb-application-error,#access-denied-error-list","#cmdb-application-error,#ajax-error-list");
            });
    },
    onPageChange: function(page, sizePerPage) {
        jQuery(document).scrollTop(0);
        this.getApplications(page,globals.order_Type,globals.order_By,globals.perPage,globals.filterParam,globals.searchTerm);
    },
    onSortChange: function(sortName, sortOrder) {
        this.getApplications(1,sortOrder,sortName,globals.perPage,globals.filterParam,globals.searchTerm);
    },
    picFormatter: function(cell){
        return "<div class='preview_pic avatar-text text-center thumb profile-bg-0'>S</div>"+cell;
    },
    linkToSoftwareFormatter: function(cell,row){
        // return "<div class="preview_pic avatar-text text-center thumb profile-bg-0">S</div>"+cell;
        return "<a href='/cmdb/applications/"+row.id+"'>"+escapeHtml(row.name)+"</a>";
    },
    statusFormatter: function(cell){
        return (cell !== null) ? translationProps.statusMap[cell] : translationProps.statusMap[4]; // status should be 'Discovered' when status is empty
    },
    softwareCategoryFormatter: function(cell,row){
        return (row.category_id !== null) ? escapeHtml(row.category.name) : "--";
    },
    manufacturerFormatter: function(cell,row){
        return (row.manufacturer_id !== null) ? escapeHtml(row.manufacturer.name) : "--";
    },
    nullFormatter: function(cell){
        return (cell !== null) ? escapeHtml(cell) : "--";
    },
    _setTableOption: function(){
        jQuery(".react-bs-table-no-data").toggleClass("react-bs-table-no-data-text",this.state.isDataFetched);
        if(this.state.isDataFetched){
            if(this.state.activeFilter == "all" && this.state.data.length === 0 && this.state.searchTermFilter === null){
                jQuery("#SAM_list").hide();
                jQuery("#cmdb-application-error,#no-software").show();
            }
            else{
                return(
                    createReactElement("div",null,
                        [
                            createReactElement("div",{id: "no-softwares-in-view"},null),
                            createReactElement("div",{className: "no-data-text"},translationProps.no_data_in_view)
                        ]
                    )
                );
            }
        }else{
            return(
                React.createElement(loaderSAM,{divId: "sam_list_page"}, null)
            );
        }
    },
    loadFromFilter: function(filterParam){
        var that = this;
        return function (e) {
            that.getApplications(1,globals.order_Type,globals.order_By,globals.perPage,filterParam,globals.searchTerm);
        };
    },
    searchFilter: function(e){
        srchVal = e.target.value;
        if(srchVal === ""){
            this.getApplications(1,globals.order_Type,globals.order_By,globals.perPage,globals.filterParam,null);
        }
        else if(srchVal.length > 1 && !(/^\s*$/.test(srchVal))){
            this.getApplications(1,globals.order_Type,globals.order_By,globals.perPage,globals.filterParam,srchVal);
        }
    },
    goToPreviousPage: function(){
        this.getApplications(this.state.currentPage - 1,globals.order_Type,globals.order_By,globals.perPage,globals.filterParam,globals.searchTerm);
    },
    goToNextPage: function(){
        this.getApplications(this.state.currentPage + 1,globals.order_Type,globals.order_By,globals.perPage,globals.filterParam,globals.searchTerm);
    },
    startLoading: function(){
        jQuery(".react-bs-table-pagination").hide();
        this.setState( { isDataFetched: false, data: [], disablePrev: true, disableNext: true });
    },
    onRowSelect: function(row,isSelected,e) {
        if(isSelected){
            this.setState({
                selected: this.state.selected.concat((this.state.data.filter(function(a) {return a.id==row.id;})).map(function(b){return b.id;})),
                enableBulkUpdate: true
                // showSelectAll: (this.state.selected.length == this.state.data.length-1) ? true : false
            });
        }
        else{
            if(this.state.selected.length == 1){
                this.setState({
                    enableBulkUpdate: false
                });
            }
            this.setState({
                selected: this.state.selected.filter(function(r){return r != row.id;})
                // showSelectAll: false
            });
        }
    },
    onSelectAll: function(isSelected){
        if (isSelected) {
            this.setState({
                selected : this.state.data.map(function(r){return r.id;}),
                enableBulkUpdate : true
                // showSelectAll : true
            });
        } else {
            this.setState({
                selected : [],
                enableBulkUpdate : false
                // showSelectAll : false
            });
        }
    },
    showFeedback: function(){
        var that = this;
        this.setState({
            showFeedbackBox : true,
            showFeedbackThanks : false,
            showFeedbackBoxSend : (this.state.feedbackMsg.length > 0) ? true : false
        });
        setTimeout(function(){
            that.refs.myInp.focus();
        },0);
    },
    hideFeedback: function(){
        this.setState({
            showFeedbackBox : false,
            showFeedbackThanks : false
        });
    },
    enableFeedbackSend: function(e){
        feedbackVal = e.target.value;
        this.setState({
            feedbackMsg : feedbackVal,
            showFeedbackBoxSend : (feedbackVal.length > 0) ? true : false
        });
    },
    sendFeedback: function(){
        var that = this;
        if(this.state.feedbackMsg.length > 0){
            axios({
                method: "POST",
                url: "/feedback",
                withCredentials: true,
                data:{
                    "feedback_msg" : that.state.feedbackMsg,
                    "feedback_subject" : "SAM",
                    "feedback_email_type": "SAM",
                    "feedback_mail_type" : "SAM Feedback"
                }
            })
                .then(function(response) {
                    that.setState({
                        showFeedbackBox : false,
                        showFeedbackThanks : true,
                        feedbackMsg : ""
                    });
                    setTimeout(function(){
                        that.setState({
                            showFeedbackThanks : false
                        });
                    },2000);
                })
                .catch(function(error) {
                    that.setState({
                        showFeedbackBox : false,
                        showFeedbackThanks : true,
                        feedbackMsg : ""
                    });
                    setTimeout(function(){
                        that.setState({
                            showFeedbackThanks : false
                        });
                    },2000);
                });
        }
    },
    onStatusChange: function(status){
        var that = this;
        return function (e) {
            that.callBulkUpdate(status,null);
        };
    },
    callBulkUpdate: function(status_id,software_category){
        var that = this;
        var setParams = "{";
        setParams += '"ids":['+this.state.selected.toString()+"]";
        if(status_id !== null){
            setParams += ',"status_id":'+ status_id;
        }
        if(software_category !== null){
            setParams += ',"category":"'+ software_category+'"';
        }
        setParams +="}";
        axios({
            method: "PUT",
            // url: "http://localhost.freshservice-dev.com:3007/api/_/applications/bulk",
            url: "/api/_/applications/bulk",
            dataType: "application/json",
            headers: {
                "Content-Type": "application/json"
            },
            data:setParams
        })
            .then(function(response) {
                jQuery("#sam_bulk-submit").removeClass("disabled").text(translationProps.assign);
                jQuery("#sam_bulk-cancel").removeClass("disabled");
                jQuery("#sam_bulk").modal("hide");
                if(response.status == 200){
                    err_msg = translationProps.update_success + " " +response.data.applications.succeeded.length + " " + translationProps.update_software;
                    ItilUtil.flashMsg(err_msg, null, 5000);
                }
                else if(response.status == 207){
                    err_msg = translationProps.update_success + " " +response.data.applications.succeeded.length + " " + translationProps.update_software + " " +translationProps.update_failure + " " +response.data.applications.failed.length + " " + translationProps.update_software + " " +translationProps.please_try_later;
                    ItilUtil.flashMsg(err_msg, null, 5000);
                }
                that.setState({
                    showInvalidJson: false
                });
                jQuery("#s2id_softwareCategoryUpdate a").removeClass("errorBox");
                that.getApplications(globals.page,globals.order_Type,globals.order_By,globals.perPage,globals.filterParam,globals.searchTerm);
                return null;
            })
            .catch(function(error) {
                if(error.response && error.response.status == 400 && error.response.data.description == "Validation failed"){
                    jQuery("#sam_bulk").modal("hide");
                    err_msg = error.response.data.errors[0].field + " : " + error.response.data.errors[0].message;
                    ItilUtil.flashMsg(err_msg, null, 5000);
                }
                else if(error.response && error.response.status == 400 && error.response.data.code == "invalid_json"){
                    that.setState({
                        showInvalidJson : true
                    });
                    jQuery("#s2id_softwareCategoryUpdate a").addClass("errorBox");
                    jQuery("#sam_bulk-submit").removeClass("disabled").text(translationProps.assign);
                    jQuery("#sam_bulk-cancel").removeClass("disabled");
                }
                else{
                    handleErrors(error,"#SAM_list","#cmdb-application-error,#access-denied-error-list","#cmdb-application-error,#ajax-error-list");
                }
            });
    },
    // selectionBarAll: function(){
    //   this.setState({

    //   })
    // },
    initialiseSelect2Components: function(){
        var that = this,i = -1;
        jQuery("#softwareCategoryUpdate").select2({
            multiple: false,
            data: [],
            placeholder: translationProps.software_update_placeholder,
            allowClear: true,
            minimumInputLength: 2,
            maximumInputLength: 255,
            ajax: {
                // url: "http://localhost.freshservice-dev.com:3007/api/_/application_categories/suggest",
                url: "/api/_/application_categories/suggest",
                dataType: "json",
                withCredentials: true,
                cache: true,
                data: function (term) {
                    return { search_term: term };
                },
                results: function (data) {
                    var results = [];
                    jQuery.each(data.application_categories, function(i, item){
                        var result = escapeHtml(item.name);
                        results.push({ id: item.id, text: result });
                    });
                    return { results: results };
                }
            },
            createSearchChoice:function(term, data) {
                //Check if not already existing & then return
                if (jQuery(data).filter(function() {
                    return ItilUtil.unEscapeSpecialChars(this.text.toLowerCase()).localeCompare(term.toLowerCase())===0; }).length===0
                )
                    return { id: i--, text: term,customCreate: true };
            },
            formatResult: function (data) {
                if (data.customCreate) {
                    return translationProps.add_and_assign+' "'+ escapeHtml(data.text) +'"';
                }
                return data.text;
            }
        }).on("change",function(obj){
            that.setState({
                showInvalidJson : false
            });
            jQuery("#s2id_softwareCategoryUpdate a").removeClass("errorBox");
            if(obj.added && !(/^\s*$/.test(obj.added.text))){
                jQuery("#sam_bulk-submit").removeClass("disabled");
            }
            else{
                jQuery("#sam_bulk-submit").addClass("disabled");
            }
        });

        jQuery(document).off("click", "#sam_bulk-submit").on("click","#sam_bulk-submit",function(){
            var data = jQuery("#s2id_softwareCategoryUpdate").select2("data");
            if(data !== null){
                jQuery("#sam_bulk-submit").addClass("disabled").text(translationProps.assigning);
                jQuery("#sam_bulk-cancel").addClass("disabled");
                that.callBulkUpdate(null,data.text);
            }
        });

        jQuery(document).on("shown", "#sam_bulk", function (e) {
            jQuery("#s2id_softwareCategoryUpdate").select2("focus");
        });

        jQuery(document).on("hide", "#sam_bulk", function (e) {
            jQuery("#s2id_softwareCategoryUpdate").select2("val", "");
            jQuery("#sam_bulk-submit").addClass("disabled").text(translationProps.assign);
            jQuery("#sam_bulk-cancel").removeClass("disabled");
            jQuery("#s2id_softwareCategoryUpdate a").removeClass("errorBox");
            that.setState({
                showInvalidJson : false
            });
        });
    },
    render: function() {
        return (
            createReactElement("div",{},
                [
                    createReactElement("div",{id:"sticky_header",rel:"sticky", className:"tkt-details-sticky clearfix"},
                        [
                            createReactElement("div",{className: "leftFilter pull-left",id:"all-views"},
                                [
                                    createReactElement("div",{className: "view_filters"},
                                        [
                                            createReactElement("div",{className: "link-item"},
                                                [
                                                    createReactElement("p",{className: "current_page_lead"},
                                                        [
                                                            createReactElement("span",null,translationProps.software+" - "),
                                                            createReactElement("div",{className: "btn-group" },
                                                                [
                                                                    createReactElement("a",{className: "btn dropdown-toggle", "data-toggle":"dropdown" },
                                                                        [
                                                                            translationProps.applicationsFilterMap[this.state.activeFilter],
                                                                            createReactElement("ins",{className: "ficon-caret-down"},null)
                                                                        ]
                                                                    ),
                                                                    createReactElement("ul",{className: "dropdown-menu fd-menu software-filter-dropdown", role: "menu", id: "leftViewMenu"},
                                                                        [
                                                                            createReactElement("li", {className: ((this.state.activeFilter == "all") ? "active" : ""), onClick: this.loadFromFilter("all") }, translationProps.applicationsFilterMap["all"]),
                                                                            createReactElement("li", {className: ((this.state.activeFilter == "managed") ? "active" : ""), onClick: this.loadFromFilter("managed")}, translationProps.applicationsFilterMap["managed"]),
                                                                            createReactElement("li", {className: ((this.state.activeFilter == "ignored") ? "active" : ""), onClick: this.loadFromFilter("ignored") }, translationProps.applicationsFilterMap["ignored"]),
                                                                            createReactElement("li", {className: ((this.state.activeFilter == "blacklisted") ? "active" : ""), onClick: this.loadFromFilter("blacklisted")}, translationProps.applicationsFilterMap["blacklisted"])
                                                                        ]
                                                                    )
                                                                ]
                                                            )
                                                        ]
                                                    )
                                                ]
                                            )
                                        ]
                                    )
                                ]
                            ),
                            createReactElement("div",{className: "feedback-menu pull-right" },
                                [
                                    createReactElement("a",{className: "ficon-comment-multi tooltip", id: "sam-feedback-link","data-offset":12, title: translationProps.feedback_title, onClick: this.showFeedback},null),
                                    createReactElement("div",{className: "feedback-box tooltip "+(this.state.showFeedbackBox ? "inline-block" : "hide"), id: "sam-feedback-box",title: ""},
                                        [
                                            createReactElement("div",{className: "feedback-box-header"},
                                                [
                                                    createReactElement("div",{className: "feedback-admin-pic pull-left"},null),
                                                    createReactElement("h4",null,translationProps.feedback_header),
                                                    createReactElement("i",{className: "close",id: "sam-feedback-box-close",onClick: this.hideFeedback },null),
                                                ]
                                            ),
                                            createReactElement("div",{className: "feedback-box-msg"},
                                                [
                                                    createReactElement("textarea",{placeholder: translationProps.feedback_placeholder,id: "sam-feedback-msg", ref: "myInp",value: this.state.feedbackMsg, onChange: this.enableFeedbackSend}),
                                                    createReactElement("button",{id: "sam-feedback-btn",className : "btn btn-link "+(this.state.showFeedbackBoxSend ? "active" : ""), onClick: this.sendFeedback},translationProps.feedback_send)
                                                ]
                                            )
                                        ]
                                    ),
                                    createReactElement("div",{className: "feedback-sent clearfix "+(this.state.showFeedbackThanks ? "show-feedback-sent" : "hide"),id : "sam-feedback-sent"},
                                        [
                                            createReactElement("div",{className: "feedback-given pull-left"},
                                                createReactElement("img",{src: "/assets/itil/success_image.png",alt: translationProps.feedback_thanks},null)
                                            ),
                                            createReactElement("div",{className: "feedback-sent-msg pull-left"},
                                                [
                                                    createReactElement("h4",null,translationProps.feedback_reply_note_one),
                                                    createReactElement("p",null,translationProps.feedback_reply_note_two),
                                                ]
                                            )
                                        ]
                                    ),
                                ]
                            ),
                            createReactElement("div",{className: "pull-right mr15", id: "sam_take_a_tour" },
                                createReactElement("a",{href: "javascript:void(0)"}, translationProps.take_a_tour)
                            )
                        ]
                    ),
                    createReactElement("div",{className: "navigationbar"},
                        [
                            createReactElement("div",{className: "searchBox "+(this.state.enableBulkUpdate ? "hide" : "inline-block")},
                                [
                                    createReactElement("input",{type: "text",placeholder: translationProps.searchPlaceholder, value: this.state.searchTerm, onChange: this.searchFilter, maxLength: 255}, null)
                                ]
                            ),
                            createReactElement("div", {className:  (this.state.enableBulkUpdate ? "inline-block" : "hide")},
                                [
                                    createReactElement("div",{className: "btn-group" },
                                        [
                                            createReactElement("a",{className: "btn dropdown-toggle", "data-toggle":"dropdown" },
                                                [
                                                    translationProps.set_status,
                                                    createReactElement("ins",{className: "ficon-caret-down"},null)
                                                ]
                                            ),
                                            createReactElement("ul",{className: "dropdown-menu fd-menu software-status-dropdown", role: "menu", id: "statusUpdate"},
                                                [
                                                    createReactElement("li", {className: "", onClick: this.onStatusChange(3)}, translationProps.applicationsFilterMap["managed"]),
                                                    createReactElement("li", {className: "", onClick: this.onStatusChange(2) }, translationProps.applicationsFilterMap["ignored"]),
                                                    createReactElement("li", {className: "", onClick: this.onStatusChange(1)}, translationProps.applicationsFilterMap["blacklisted"])
                                                ]
                                            )
                                        ]
                                    ),
                                    // createReactElement("input",{className: "selectBox", id: "statusUpdate"}, null ),
                                    createReactElement("a",{className: "btn", id: "sam_bulk_update", "data-target": "#sam_bulk","data-height": "700px","data-width": "700px","title": translationProps.update_title,"data-submit-label": translationProps.assign,"data-submit-class": "btn btn-primary disabled","data-close-label": translationProps.cancel, "rel": "freshdialog"},translationProps.assign_category),
                                    createReactElement("div",{className: "bulk-Update hide", id: "sam_bulk"},
                                        [
                                            createReactElement("input",{className: "selectBox", id: "softwareCategoryUpdate"}, null ),
                                            createReactElement("div",null,
                                                [
                                                    createReactElement("label",{className: "error "+(this.state.showInvalidJson ? "inline-block" : "hide"), id: "json-error",for: "s2id_softwareCategoryUpdate"}, translationProps.invalid_json )
                                                ]
                                            ),
                                        ]
                                    ),
                                ]
                            ),
                            createReactElement("div",{ className: "toolbar_pagination"},
                                [
                                    createReactElement("a",{ title: "Previous", className: "tooltip prev_page "+ (this.state.disablePrev ? "disabled" : ""), onClick: this.goToPreviousPage },React.createElement("span", {className: "ficon-caret-left"})),
                                    createReactElement("a",{ title: "Next", className: "tooltip next_page "+ (this.state.disableNext ? "disabled" : "") , onClick: this.goToNextPage },React.createElement("span", {className: "ficon-caret-right"}))
                                ]
                            ),
                            createReactElement("div",{ className: "software-list-total-count" },this.state.paginationText )
                        ]
                    ),
                    // createReactElement("div", { className: "selection-bar "+(this.state.showSelectAll ? "block" : "hide")},
                    //   [
                    //     createReactElement("strong",null,"25"),
                    //     " applications are selected. ",
                    //     createReactElement("a",{ className: "select-all underline "+(this.state.morePages ? "block" : "hide"), onClick: this.selectionBarAll},
                    //       [
                    //         "Select all ",
                    //         createReactElement("strong",null,"43"),
                    //         " applications"
                    //       ])
                    //   ]
                    // ),
                    createReactElement(
                        BootstrapTable, {
                            data: this.state.data,
                            remote: true,
                            pagination: true,
                            hover: true,
                            condensed: true,
                            selectRow: {
                                mode: "checkbox",
                                hideSelectColumn: (!this.state.enableCheckbox),
                                onSelect: this.onRowSelect,
                                selected: this.state.selected,
                                onSelectAll: this.onSelectAll,
                                columnWidth: "40px"
                            },
                            fetchInfo: { dataTotalSize: this.state.totalDataSize },
                            options: {
                                noDataText: this._setTableOption(),
                                sizePerPage: this.state.sizePerPage,
                                onPageChange: this.onPageChange,
                                page: this.state.currentPage,
                                onSortChange: this.onSortChange,
                                hideSizePerPage: true,
                                paginationPosition: "bottom",
                                sortName: "name",
                                sortOrder: "asc"
                            }
                        },
                        createReactElement( TableHeaderColumn, { dataField: "id", isKey: true, hidden: true }, translationProps.product_Id),
                        createReactElement( TableHeaderColumn, { dataField: "name", dataSort: this.state.enableSort, defaultASC: true, dataFormat: this.linkToSoftwareFormatter, width: "30%" }, translationProps.software),
                        createReactElement( TableHeaderColumn, { dataField: "status_id", dataSort: this.state.enableSort, defaultASC: true, dataFormat: this.statusFormatter, width: "13%" }, translationProps.status),
                        createReactElement( TableHeaderColumn, { dataField: "category_id", dataSort: this.state.enableSort, defaultASC: true, dataFormat: this.softwareCategoryFormatter, width: "20%" }, translationProps.software_category),
                        createReactElement( TableHeaderColumn, { dataField: "installation_count", dataSort: this.state.enableSort, defaultASC: true, dataFormat: this.nullFormatter, width: "17%"}, translationProps.installation_count),
                        createReactElement( TableHeaderColumn, { dataField: "manufacturer_id", dataSort: this.state.enableSort, defaultASC: true, dataFormat: this.manufacturerFormatter, width: "20%" }, translationProps.publisher)
                    )
                ]
            )
        );
    }
});
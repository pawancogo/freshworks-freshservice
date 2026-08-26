var samSoftwareListGlobals,configItemDisplayId,srchVal,search_length;
var assetSoftwareSortByMap = {
    "app.name" : "app",
    "app.status_id" : "status",
    "version" : "version"
};

var listSamSoftware = createReactClass({
    getInitialState: function() {
        samSoftwareListGlobals = {
            page: 1,
            perPage: 20,
            searchTerm: null,
            order_By: "app.name",
            order_Type: "asc"
        };
        configItemDisplayId = this.props.config_item_display_id;
        sam_fetch_call = null;
        return {
            sizePerPage: 20,
            data: [],
            totalDataSize: 0,
            currentPage: 1,
            selected: [],
            paginationText: "",
            disablePrev: true,
            disableNext: true,
            isDataFetched: false,
            searchTerm: null,
            enableSort: true
        };
    },
    componentDidMount: function() {
        this.getSoftwares(samSoftwareListGlobals.page,samSoftwareListGlobals.order_Type,samSoftwareListGlobals.order_By,samSoftwareListGlobals.perPage,samSoftwareListGlobals.searchTerm);
    },
    getSoftwares: function(pageNo,orderType,orderBy,perPage,searchTermParam) {
        this.startLoading();
        var that = this;
        var setParams = {
            per_page: perPage,
            page: pageNo,
            order_type: orderType,
            order_by: assetSoftwareSortByMap[orderBy],
            include: "app"
        };
        if(searchTermParam !== null){
            setParams.search_term = searchTermParam;
        }
        if(this.sam_fetch_call){
            cancel("Cancel previous call");
        }
        this.sam_fetch_call = axios({
            method: "GET",
            // url: "http://localhost.freshservice-dev.com:3007/api/_/assets/"+configItemDisplayId+"/applications",
            url: "/api/_/assets/"+configItemDisplayId+"/applications",
            dataType: "application/json",
            params: setParams,
            cancelToken: new CancelToken(
                function executor(c) {
                    cancel = c;
                }
            )
        })
            .then(function(response) {
                that.setState({
                    data: response.data.applications,
                    currentPage: pageNo,
                    sizePerPage: perPage,
                    totalDataSize: response.headers["x-total-count"],
                    paginationText: ((response.headers["x-total-count"] > 0) ? ((perPage*(pageNo-1))+1) : 0)+" - "+((perPage*pageNo) > response.headers["x-total-count"] ? response.headers["x-total-count"] : (perPage*pageNo))+" "+translationProps.showing_of+" "+response.headers["x-total-count"],
                    disablePrev: pageNo === 1 ? true : false,
                    disableNext: (perPage*(pageNo)) >= (response.headers["x-total-count"]) ? true : false,
                    isDataFetched: true,
                    enableSort : (response.data.applications.length === 0) ? false : true
                });

                samSoftwareListGlobals.order_Type = orderType;
                samSoftwareListGlobals.order_By = orderBy;
                samSoftwareListGlobals.page = pageNo;
                samSoftwareListGlobals.searchTerm = searchTermParam;

                if(response.headers["x-total-count"] > 20){
                    jQuery(".react-bs-table-pagination").show();
                }
            })
            .catch(function(error) {
                if(error.message !== "Cancel previous call"){
                    jQuery("#list_sam_software").hide();
                    jQuery("#ajax-error-list").show();
                }
            });
    },
    exportSoftware: function() {
        var payload = {
            export_type: 'asset_installations',
            asset_id: configItemDisplayId
        };
        axios({
            method: "POST",
            url: "/api/_/software/export",
            dataType: "application/json",
            data: payload
        })
        .then(function() {
            ItilUtil.showToastr(translationProps.export_success);
        })
        .catch(function() {
            ItilUtil.showToastr(translationProps.export_error,'error');
        });
    },
    linkToSoftwareFormatter: function(cell,row){
      return "<a href='/a/applications/"+row.app.id+"' target='_blank'>"+escapeHtml(row.app.name)+"</a>";
    },
    statusFormatter: function(cell,row){
        return (row.app.status_id !== null) ? translationProps.statusMap[row.app.status_id] : translationProps.statusMap[4]; // status should be 'Discovered' when status is empty
    },
    nullFormatter: function(cell){
        return (cell !== null) ? escapeHtml(cell) : "--";
    },
    _setTableOption: function(){
        jQuery(".react-bs-table-no-data").toggleClass("react-bs-table-no-data-text",this.state.isDataFetched);
        if(this.state.isDataFetched){
            return translationProps.software_list_no_data_available;
        }else{
            return(
                React.createElement(loaderSAM,{divId: "sam_software_table"}, null)
            );
        }
    },
    goToPreviousPage: function(){
        this.getSoftwares(this.state.currentPage - 1,samSoftwareListGlobals.order_Type,samSoftwareListGlobals.order_By,samSoftwareListGlobals.perPage,samSoftwareListGlobals.searchTerm);
    },
    goToNextPage: function(){
        this.getSoftwares(this.state.currentPage + 1,samSoftwareListGlobals.order_Type,samSoftwareListGlobals.order_By,samSoftwareListGlobals.perPage,samSoftwareListGlobals.searchTerm);
    },
    onSortChange: function(sortName, sortOrder) {
        this.getSoftwares(1,sortOrder,sortName,samSoftwareListGlobals.perPage,samSoftwareListGlobals.searchTerm);
    },
    onPageChange: function(page, sizePerPage) {
        jQuery(document).scrollTop(0);
        this.getSoftwares(page,samSoftwareListGlobals.order_Type,samSoftwareListGlobals.order_By,samSoftwareListGlobals.perPage,samSoftwareListGlobals.searchTerm);
    },
    clearSearch: function() {
        this.setState( { searchTerm: null });
        this.getSoftwares(samSoftwareListGlobals.page,samSoftwareListGlobals.order_Type,samSoftwareListGlobals.order_By,samSoftwareListGlobals.perPage,null);
    },
    setSearch: function(e){
        srchVal = e.target.value;
        this.setState( {searchTerm: srchVal} );
    },
    searchFilter: function(e){
        if(e.which === 13)
        {
            srchVal = e.target.value;
            search_length = srchVal.length;

            if(srchVal === ""){
                this.getSoftwares(1,samSoftwareListGlobals.order_Type,samSoftwareListGlobals.order_By,samSoftwareListGlobals.perPage,null);
            }
            else if(search_length > 2 && !(/^\s*$/.test(srchVal))){
                this.getSoftwares(1,samSoftwareListGlobals.order_Type,samSoftwareListGlobals.order_By,samSoftwareListGlobals.perPage,srchVal);
            }
        }
    },
    startLoading: function(){
        jQuery(".react-bs-table-pagination").hide();
        this.setState( { isDataFetched: false, data: [], disablePrev: true, disableNext: true });
    },
    canRenderExportButton: function() {
        return this.props.has_export_privilege;
    },
    render: function() {
        return (
            createReactElement("div",{},
                [
                    createReactElement("div",{className: "navigationbar"},
                        [
                            createReactElement("div",{className: "searchBox"},
                                [
                                    createReactElement("input",{type: "text",name: "focus", placeholder: translationProps.software_list_searchPlaceholder, className: "search-box", required:"true", value: this.state.searchTerm, onKeyDown: this.searchFilter, onChange: this.setSearch }),
                                    createReactElement("span",{className: "close-icon", type: "reset", onClick: this.clearSearch}, null)
                                ]
                            ),
                            createReactElement("div",{className: "pagination"},
                                [
                                    createReactElement("div",{ className: "toolbar_pagination"},
                                        [
                                            createReactElement("a",{ title: "Previous", className: "tooltip prev_page "+ (this.state.disablePrev ? "disabled" : ""), onClick: this.goToPreviousPage },React.createElement("span", {className: "ficon-caret-left"})),
                                            createReactElement("a",{ title: "Next", className: "tooltip next_page "+ (this.state.disableNext ? "disabled" : "") , onClick: this.goToNextPage },React.createElement("span", {className: "ficon-caret-right"}))
                                        ]
                                    ),
                                    createReactElement("div",{ className: "software-list-total-count" },this.state.paginationText )
                                ]
                            ),
                            this.canRenderExportButton() && createReactElement("div",{className: "software-export inline-block"},
                                [
                                    createReactElement("a",{ title: translationProps.export, className: "tooltip", onClick: this.exportSoftware }, translationProps.export)
                                ]
                            )
                        ]
                    ),
                    createReactElement(
                        BootstrapTable, {
                            data: this.state.data,
                            remote: true,
                            pagination: true,
                            hover: true,
                            condensed: true,
                            fetchInfo: { dataTotalSize: this.state.totalDataSize },
                            options: {
                                noDataText: this._setTableOption(),
                                sizePerPage: this.state.sizePerPage,
                                page: this.state.currentPage,
                                onSortChange: this.onSortChange,
                                onPageChange: this.onPageChange,
                                hideSizePerPage: true,
                                sortName: "app.name",
                                sortOrder: "asc"
                            }
                        },
                        createReactElement( TableHeaderColumn, { dataField: "app.id", isKey: true, hidden: true }, translationProps.product_Id),
                        createReactElement( TableHeaderColumn, { dataField: "app.name", dataFormat: this.linkToSoftwareFormatter, dataSort: this.state.enableSort, defaultASC: true, width: "50%" }, translationProps.software),
                        createReactElement( TableHeaderColumn, { dataField: "version", dataFormat: this.nullFormatter, dataSort: this.state.enableSort, defaultASC: true, width: "25%"}, translationProps.version),
                        createReactElement( TableHeaderColumn, { dataField: "app.status_id", dataFormat: this.statusFormatter, dataSort: this.state.enableSort, defaultASC: true, width: "25%" }, translationProps.status)
                    )
                ]
            )
        );
    }
});
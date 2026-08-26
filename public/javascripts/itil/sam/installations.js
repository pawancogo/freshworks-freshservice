var installationSortByMap = {
    "asset_id": "asset",
    "version": "version",
    "user.id": "user",
    "department.id": "department",
    "installed_date": "installed_date"
};
var applicationInstallations = createReactClass({
    getInitialState: function() {
        installationGlobals = {
            order_By: "asset_id",
            order_Type: "asc",
            page: 1,
            perPage: 20
        };
        appId = this.props.appId;
        sam_fetch_call = null;
        return {
            sizePerPage: installationGlobals.perPage,
            data: [],
            totalDataSize: 0,
            currentPage: 1,
            selected: [],
            paginationText: "",
            disablePrev: true,
            disableNext: true,
            isDataFetched: false,
            enableSort: true
        };
    },
    componentDidMount: function() {
        this.getApplicationInstallations(installationGlobals.page,installationGlobals.order_Type,installationGlobals.order_By,installationGlobals.perPage);
    },
    getApplicationInstallations: function(pageNo,orderType,orderBy,perPage) {
        this.startLoading();
        var that = this;
        if(this.sam_fetch_call){
            cancel("Cancel previous call");
        }
        this.sam_fetch_call = axios({
            method: "GET",
            // url: "http://localhost.freshservice-dev.com:3007/api/_/applications/"+appId+"/installations",
            url: "/api/_/applications/"+appId+"/installations",
            dataType: "application/json",
            params: {
                per_page: 20,
                page: pageNo,
                order_type: orderType,
                order_by: installationSortByMap[orderBy]
            },
            cancelToken: new CancelToken(
                function executor(c) {
                    cancel = c;
                }
            )
        })
            .then(function(response) {
                jQuery("#installation_count").text("("+response.headers["x-total-count"]+")");
                that.setState({
                    data: response.data.installations,
                    currentPage: pageNo,
                    sizePerPage: perPage,
                    totalDataSize: response.headers["x-total-count"],
                    paginationText: ((response.headers["x-total-count"] > 0) ? ((perPage*(pageNo-1))+1) : 0)+" - "+((perPage*pageNo) > response.headers["x-total-count"] ? response.headers["x-total-count"] : (perPage*pageNo))+" "+translationProps.showing_of+" "+response.headers["x-total-count"],
                    disablePrev: pageNo === 1 ? true : false,
                    disableNext: (perPage*(pageNo)) >= (response.headers["x-total-count"]) ? true : false,
                    isDataFetched: true,
                    enableSort : (response.data.installations.length === 0) ? false : true
                });
                installationGlobals.order_Type = orderType;
                installationGlobals.order_By = orderBy;
                installationGlobals.page = pageNo;

                if(response.headers["x-total-count"] > 20){
                    jQuery("#installations .react-bs-table-pagination").show();
                }
            })
            .catch(function(error) {
                handleErrors(error,"#SAM_Detail,.sam-detail-sticky","#cmdb-application-error,#access-denied-error-list","#cmdb-application-error,#ajax-error-list");
            });
    },
    onPageChange: function(page, sizePerPage) {
        jQuery(document).scrollTop(0);
        this.getApplicationInstallations(page,installationGlobals.order_Type,installationGlobals.order_By,installationGlobals.perPage);
    },
    onSortChange: function(sortName, sortOrder) {
        this.getApplicationInstallations(1,sortOrder,sortName,installationGlobals.perPage);
    },
    linkToAssetFormatter: function(cell,row){
        return (row.asset_id !== null) ? "<a href='/cmdb/items/"+row.asset.id+"' target='_blank'>"+escapeHtml(row.asset.name)+"</a>" : "--";
    },
    userFormatter: function(cell,row){
        return (!_.isEmpty(row.user)) ? "<a href='/users/"+row.user.id+"' target='_blank'>"+escapeHtml(row.user.name)+"</a>" : "--";
    },
    departmentFormatter: function(cell,row){
        return (!_.isEmpty(row.department)) ? "<a href='/itil/departments/"+row.department.id+"' target='_blank'>"+escapeHtml(row.department.name)+"</a>" : "--";
    },
    dateFormatter: function(cell,row){
        return (cell !== null) ? moment(cell).utcOffset(cell).format("ddd, DD MMM YYYY") : "--";
    },
    nullFormatter: function(cell){
        return (cell !== null) ? escapeHtml(cell) : "--";
    },
    _setTableOption: function(){
        jQuery(".react-bs-table-no-data").toggleClass("react-bs-table-no-data-text",this.state.isDataFetched);
        if(this.state.isDataFetched){
            return translationProps.no_installations_available;
        }else{
            return(
                React.createElement(loaderSAM,{divId: "sam_installation_table"}, null)
            );
        }
    },
    goToPreviousPage: function(){
        this.getApplicationInstallations(this.state.currentPage - 1,installationGlobals.order_Type,installationGlobals.order_By,installationGlobals.perPage);
    },
    goToNextPage: function(){
        this.getApplicationInstallations(this.state.currentPage + 1,installationGlobals.order_Type,installationGlobals.order_By,installationGlobals.perPage);
    },
    startLoading: function(){
        jQuery(".react-bs-table-pagination").hide();
        this.setState( { isDataFetched: false, data: [], disablePrev: true, disableNext: true });
    },
    render: function() {
        return (
            createReactElement("div",{},
                [
                    createReactElement("div",{className: "navigationbar"},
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
                                onPageChange: this.onPageChange,
                                page: this.state.currentPage,
                                onSortChange: this.onSortChange,
                                hideSizePerPage: true,
                                paginationPosition: "bottom",
                                sortName: "asset_id",
                                sortOrder: "asc"
                            }
                        },
                        createReactElement( TableHeaderColumn, { dataField: "id", isKey: true, hidden: true }, translationProps.installation_id),
                        createReactElement( TableHeaderColumn, { dataField: "asset_id", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.linkToAssetFormatter }, translationProps.installed_machine),
                        createReactElement( TableHeaderColumn, { dataField: "version", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.nullFormatter }, translationProps.version),
                        createReactElement( TableHeaderColumn, { dataField: "user.id", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.userFormatter }, translationProps.user),
                        createReactElement( TableHeaderColumn, { dataField: "department.id", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.departmentFormatter }, this.props.department),
                        createReactElement( TableHeaderColumn, { dataField: "installed_date", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.dateFormatter }, translationProps.installation_date)
                    )
                ]
            )
        );
    }
});
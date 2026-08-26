var showDetailPage,vendor_id;
var licensesSortByMap = {
    "name": "name",
    "license_type": "license_type",
    "created_at": "created_at",
    "status_id": "status",
    "license_count": "license_count",
    "expiry_date": "expiry_date"
};
var applicationLicenses = createReactClass({
    getInitialState: function() {
        licensesGlobals = {
            order_By: "created_at",
            order_Type: "desc",
            page: 1,
            perPage: 20
        };
        appId = this.props.applicationId;
        vendor_id = this.props.vendorId;
        software_contract_type_id = this.props.software_contract_type_id;
        sam_fetch_call = null;
        showDetailPage = null;
        return {
            sizePerPage: licensesGlobals.perPage,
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
        this.getApplicationLicenses(licensesGlobals.page,licensesGlobals.order_Type,licensesGlobals.order_By,licensesGlobals.perPage);
    },
    getApplicationLicenses: function(pageNo,orderType,orderBy,perPage) {
        this.startLoading();
        var that = this;
        if(this.sam_fetch_call){
            cancel("Cancel previous call");
        }
        this.sam_fetch_call = axios({
            method: "GET",
            // url: "http://localhost.freshservice-dev.com:3007/api/_/applications/"+appId+"/licenses",
            url: "/api/_/applications/"+appId+"/licenses",
            dataType: "application/json",
            params: {
                per_page: 20,
                page: pageNo,
                order_type: orderType,
                order_by: licensesSortByMap[orderBy]
            },
            cancelToken: new CancelToken(
                function executor(c) {
                    cancel = c;
                }
            )
        })
            .then(function(response) {
                jQuery("#licenses_count").text("("+response.headers["x-total-count"]+")");
                that.setState({
                    data: response.data.licenses,
                    currentPage: pageNo,
                    sizePerPage: perPage,
                    totalDataSize: response.headers["x-total-count"],
                    paginationText: ((response.headers["x-total-count"] > 0) ? ((perPage*(pageNo-1))+1) : 0)+" - "+((perPage*pageNo) > response.headers["x-total-count"] ? response.headers["x-total-count"] : (perPage*pageNo))+" "+translationProps.showing_of+" "+response.headers["x-total-count"],
                    disablePrev: pageNo === 1 ? true : false,
                    disableNext: (perPage*(pageNo)) >= (response.headers["x-total-count"]) ? true : false,
                    isDataFetched: true,
                    enableSort : (response.data.licenses.length === 0) ? false : true
                });
                licensesGlobals.order_Type = orderType;
                licensesGlobals.order_By = orderBy;
                licensesGlobals.page = pageNo;
                if(showDetailPage === null){
                    showDetailPage = setTimeout(function(){
                        jQuery("#SAM_page_loader").hide();
                        jQuery("#SAM_Detail_Page").show();
                        ReactDOM.render(
                            React.createElement(utilisationOverview,response_license_obj, null),
                            document.querySelector("#utilisation_overview_chart")
                        );
                    },0);
                }
                if(response.headers["x-total-count"] > 20){
                    jQuery("#licenses .react-bs-table-pagination").show();
                }
            })
            .catch(function(error) {
                handleErrors(error,"#SAM_Detail,.sam-detail-sticky","#cmdb-application-error,#access-denied-error-list","#cmdb-application-error,#ajax-error-list");
            });
    },
    onPageChange: function(page, sizePerPage) {
        jQuery(document).scrollTop(0);
        this.getApplicationLicenses(page,licensesGlobals.order_Type,licensesGlobals.order_By,licensesGlobals.perPage);
    },
    onSortChange: function(sortName, sortOrder) {
        this.getApplicationLicenses(1,sortOrder,sortName,licensesGlobals.perPage);
    },
    linkToContractFormatter: function(cell,row){
        return (row.id !== null) ? "<a href='/cmdb/contracts/"+row.id+"' target='_blank'>"+escapeHtml(row.name)+"</a>" : "--";
    },
    contractStatusFormatter: function(cell){
        return (cell !== null) ? translationProps.contractStatusMap[cell] : "--";
    },
    licenseTypeFormatter: function(cell){
        return (cell !== null) ? translationProps.licenseTypeMap[cell] : "--";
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
            return translationProps.no_licenses_available;
        }else{
            return(
                React.createElement(loaderSAM,{divId: "sam_license_table"}, null)
            );
        }
    },
    goToPreviousPage: function(){
        this.getApplicationLicenses(this.state.currentPage - 1,licensesGlobals.order_Type,licensesGlobals.order_By,licensesGlobals.perPage);
    },
    goToNextPage: function(){
        this.getApplicationLicenses(this.state.currentPage + 1,licensesGlobals.order_Type,licensesGlobals.order_By,licensesGlobals.perPage);
    },
    startLoading: function(){
        jQuery(".react-bs-table-pagination").hide();
        this.setState( { isDataFetched: false, data: [], disablePrev: true, disableNext: true });
    },
    render: function() {
        return (
            createReactElement("div",{},
                [
                    createReactElement("div",{className: "license_nav"},
                        [
                            this.props.createContractPermission && createReactElement("div",{className: "mr20", id: "sam_create_new_contract" },
                                [
                                    createReactElement("i",{className: "ficon-add"},null),
                                    createReactElement("a",{href: "/cmdb/contracts/new?contract_type_id="+software_contract_type_id+(vendor_id ? "&vendor_id="+vendor_id+"&app_id=" : "&app_id=")+appId, target: "_blank" }, translationProps.create_new_contract)
                                ]
                            ),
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
                                onPageChange: this.onPageChange,
                                page: this.state.currentPage,
                                onSortChange: this.onSortChange,
                                hideSizePerPage: true,
                                paginationPosition: "bottom",
                                sortName: "created_at",
                                sortOrder: "desc"
                            }
                        },
                        createReactElement( TableHeaderColumn, { dataField: "id", isKey: true, hidden: true }, translationProps.license_id),
                        createReactElement( TableHeaderColumn, { dataField: "name", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.linkToContractFormatter }, translationProps.contract_name),
                        createReactElement( TableHeaderColumn, { dataField: "license_type", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.licenseTypeFormatter }, translationProps.license_type),
                        createReactElement( TableHeaderColumn, { dataField: "license_count", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.nullFormatter }, translationProps.no_of_licenses),
                        createReactElement( TableHeaderColumn, { dataField: "status_id", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.contractStatusFormatter }, translationProps.status),
                        createReactElement( TableHeaderColumn, { dataField: "created_at", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.dateFormatter }, translationProps.created_date),
                        createReactElement( TableHeaderColumn, { dataField: "expiry_date", dataSort: this.state.enableSort, defaultASC: true, width: "30%", dataFormat: this.dateFormatter }, translationProps.expiry_date)
                    )
                ]
            )
        );
    }
});
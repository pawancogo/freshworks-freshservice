var showLicenseTab;
var applicationDetail = createReactClass({
    getInitialState: function() {
        appId = this.props.appId;
        sam_fetch_call = null;
        return {
            name: "",
            software_category: "",
            publisher: "",
            status: "",
            showLicense: false,
            installationTabActive: "",
            purchased_license: "--",
            available_license: "--",
            installed_license: "--",
            compliance_status: "",
            amount_spent: "--",
            users_count: "--",
            compliance_status_key: ""
        };
    },
    componentDidMount: function() {
        this.getAppDetail();
    },
    getAppDetail: function() {
        var that = this;
        if(this.sam_fetch_call){
            cancel("Cancel previous call");
        }
        this.sam_fetch_call = axios({
            method: "GET",
            // url: "http://localhost.freshservice-dev.com:3007/api/_/applications/"+appId,
            url: "/api/_/applications/"+appId,
            dataType: "application/json",
            params: {},
            cancelToken: new CancelToken(
                function executor(c) {
                    cancel = c;
                }
            )
        })
            .then(function(response) {
                showLicenseTab = (response.data.application.status_id !== null && response.data.application.status_id === 3 && that.props.contract_feature_enabled) ? true : false;
                response_license_obj = response.data.application.license_overview || {};
                response_license_obj.installation_count = response.data.application.installation_count;
                that.setState({
                    name: response.data.application.name,
                    software_category: (!_.isEmpty(response.data.application.category)) ? response.data.application.category.name : "--",
                    publisher: (!_.isEmpty(response.data.application.manufacturer)) ? response.data.application.manufacturer.name : "--",
                    publisher_id: (!_.isEmpty(response.data.application.manufacturer)) ? response.data.application.manufacturer.id : null,
                    status: (response.data.application.status_id !== null) ? translationProps.statusMap[response.data.application.status_id] : translationProps.statusMap[4], // status should be 'Discovered' when status is empty
                    showLicense: showLicenseTab,
                    purchased_license : response_license_obj["licenses_purchased"] ? (response_license_obj["licenses_purchased"] === "unlimited" ? translationProps.unlimited : response_license_obj["licenses_purchased"]) : "--",
                    available_license : response_license_obj["licenses_purchased"] ? (response_license_obj["licenses_purchased"] === "unlimited" ? translationProps.unlimited : ((response_license_obj["licenses_purchased"] - response.data.application.installation_count) < 0 ? 0 : (response_license_obj["licenses_purchased"] - response.data.application.installation_count))) : "--",
                    installed_license : response.data.application.installation_count,
                    compliance_status_key : response_license_obj["compliance_status"],
                    compliance_status : translationProps.licenseComplianceMap[response_license_obj["compliance_status"]],
                    amount_spent: that.props.currency_symbol + (response_license_obj["amount_spent"] ? ItilUtil.number_with_precision(response_license_obj["amount_spent"],2): "0.00"),
                    users_count: response_license_obj["users_count"]
                });
                jQuery(".application_name").text(response.data.application.name);
                if(!_.isEmpty(response.data.application.category)){
                    jQuery("#app_category").text(response.data.application.category.name).removeClass("hide").addClass("showAppCategory");
                }
                if(!showLicenseTab){
                    setTimeout(function(){
                        if(window.location.hash === "#licenses"){
                            that.setState({
                                installationTabActive: "active"
                            });
                        }
                        jQuery("#SAM_page_loader").hide();
                        jQuery("#SAM_Detail_Page").show();
                    },0);
                }
                return null;
            })
            .catch(function(error) {
                handleErrors(error,"#SAM_Detail,.sam-detail-sticky","#cmdb-application-error,#access-denied-error-list","#cmdb-application-error,#ajax-error-list");
            });
    },
    render: function() {
        return (
            createReactElement("div",{},
                [
                    createReactElement("div",{id:"sticky_header",rel:"sticky", className:"tkt-details-sticky clearfix sam-detail-sticky","data-scroll-top": true,"data-collapsed":true},
                        [
                            createReactElement("h3",{className: "view_name title floatl"},
                                [
                                    createReactElement("div",{className: "current_page_lead"},
                                        [
                                            createReactElement("a",{"href": "/cmdb/applications"}, translationProps.software+" / "),
                                            createReactElement("h4",{className: "application_name"},null),
                                            !this.state.showLicense && createReactElement("h4",{className: "hide",id: "app_category"},null)
                                        ]
                                    )
                                ]
                            )
                        ]
                    ),
                    createReactElement("div",{id: "SAM_Detail"},
                        [
                            this.state.showLicense && createReactElement("div",{className: "clearfix",id: "detail_visual_section"},
                                [
                                    createReactElement("div",{className: "",id: "visual_top_section"},
                                        [
                                            createReactElement("h4",{className: "application_name"},null),
                                            createReactElement("h4",{className: "hide",id: "app_category"},null)
                                        ]
                                    ),
                                    createReactElement("div",{className: "",id: "visual_main_section"},
                                        [
                                            createReactElement("div",{className: "visual_main_div",id: "compliance_section"},
                                                [
                                                    createReactElement("h4",{className: "visual_overview_text",id: ""},translationProps.software_compliance),
                                                    createReactElement("div",null,
                                                        [
                                                            createReactElement("h4",{className: "comp_status comp_status_key_"+this.state.compliance_status_key,id: "compliance_status"},this.state.compliance_status)
                                                        ]
                                                    )
                                                ]
                                            ),
                                            createReactElement("div",{id: "no-data-in-overview",className: "no-data-in-overview hide"},
                                                [
                                                    createReactElement("p",{className: "no-report-data"}),
                                                    createReactElement("p",null,translationProps.no_data_overview),
                                                    createReactElement("p",null,translationProps.no_data_create_license)
                                                ]
                                            ),
                                            createReactElement("div",{className: "visual_main_div",id: "utilisation_overview_section"},
                                                [
                                                    createReactElement("div",{id:"SAM-chart-container"},
                                                        [
                                                            createReactElement("div",{className: "",style: {width:"100%",maxWidth:"115px",margin: "0 auto"},id: "utilisation_overview_chart"},React.createElement("div",null, null)),
                                                            createReactElement("div",{className: "chart_loader",id: "utilisation_overview_chart_loading"},React.createElement(loaderSAM,{divId: "sam_chart"}, null))
                                                        ]
                                                    ),
                                                    createReactElement("div",{id: "utilisation_overview_details"},
                                                        [
                                                            createReactElement("p",{className: "visual_overview_text"},translationProps.utilisation_overview),
                                                            createReactElement("div",{className: "utilisation_overview_detail_div"},
                                                                [
                                                                    createReactElement("h4",{className: "",id: "utilisation_overview_purchased"},this.state.purchased_license),
                                                                    createReactElement("p",{className: ""},translationProps.purchased)
                                                                ]
                                                            ),
                                                            createReactElement("div",{className: "utilisation_overview_detail_div"},
                                                                [
                                                                    createReactElement("h4",{className: "",id: "utilisation_overview_installed"},this.state.installed_license),
                                                                    createReactElement("div",{className: ""},
                                                                        [
                                                                            createReactElement("i",{className: "legend_block installs"},null),
                                                                            translationProps.installs
                                                                        ]
                                                                    )
                                                                ]
                                                            ),
                                                            createReactElement("div",{className: "utilisation_overview_detail_div"},
                                                                [
                                                                    createReactElement("h4",{className: "",id: "utilisation_overview_available"},this.state.available_license),
                                                                    createReactElement("div",{className: ""},[
                                                                            createReactElement("i",{className: "legend_block available"},null),
                                                                            translationProps.available
                                                                        ]
                                                                    )
                                                                ]
                                                            )
                                                        ]
                                                    )
                                                ]
                                            ),
                                            createReactElement("div",{className: "visual_main_div",id: "user_spends_overview_section"},
                                                [
                                                    createReactElement("p",{className: "visual_overview_text"},translationProps.spend_overview),
                                                    createReactElement("div",{className: "user_spends_overview_detail_div"},
                                                        [
                                                            createReactElement("h4",{className: "",id: "no_of_users"},this.state.users_count),
                                                            createReactElement("p",{className: ""},translationProps.users)
                                                        ]
                                                    ),
                                                    createReactElement("div",{className: "user_spends_overview_detail_div"},
                                                        [
                                                            createReactElement("h4",{className: "",id: "total_spend"},this.state.amount_spent),
                                                            createReactElement("p",{className: ""},translationProps.total_spend)
                                                        ]
                                                    )
                                                ]
                                            )
                                        ]
                                    )
                                ]
                            ),
                            createReactElement("div",{className: "clearfix",id: "detail_tab_section"},
                                [
                                    createReactElement("div",null,
                                        [
                                            createReactElement("ul",{id: "applications_tabs","rel":"sticky",className: "tabs nav-tabs clearfix","data-scroll-top":true,"data-collapsed":true,"data-tabs":"tabs"},
                                                [
                                                    createReactElement("li",{className: "active "+this.state.installationTabActive},
                                                        createReactElement("a",{"href":"#installations", "data-toggle":"tab", id: "installations-tab"},
                                                            [
                                                                translationProps.installations,
                                                                createReactElement("span",{id: "installation_count"},null)
                                                            ]
                                                        )
                                                    ),
                                                    createReactElement("li",{style: (this.state.showLicense? {} : {display: "none"})},createReactElement("a",{"href":"#licenses", "data-toggle":"tab", id: "licenses-tab"},[translationProps.licenses,createReactElement("span",{id: "licenses_count"},null)])),
                                                    createReactElement("li",{className: ""},
                                                        createReactElement("a",{"href":"#properties", "data-toggle":"tab", id: "properties-tab"},translationProps.properties)
                                                    )
                                                ]
                                            ),
                                            createReactElement("div",{className: "tab-content"},
                                                [
                                                    createReactElement("div",{className: "tab-pane active "+this.state.installationTabActive,id: "installations"},
                                                        createReactElement(applicationInstallations,this.props,null)
                                                    ),
                                                    createReactElement("div",{className: "tab-pane",id: "licenses",style: (this.state.showLicense? {} : {display: "none"})},this.state.showLicense && createReactElement(applicationLicenses,{applicationId : this.props.appId, vendorId: this.state.publisher_id, createContractPermission: this.props.createContractPermission,software_contract_type_id: this.props.software_contract_type_id},null)),
                                                    createReactElement("div",{className: "tab-pane",id: "properties"},
                                                        createReactElement("div",{className: "properties_wrapper"},
                                                            [
                                                                createReactElement("div",{},
                                                                    [
                                                                        createReactElement("span",{className: "property_title"},translationProps.appname),
                                                                        createReactElement("span",{className: "property_value"},this.state.name)
                                                                    ]
                                                                ),
                                                                createReactElement("div",{},
                                                                    [
                                                                        createReactElement("span",{className: "property_title"},translationProps.software_category),
                                                                        createReactElement("span",{className: "property_value"},this.state.software_category)
                                                                    ]
                                                                ),
                                                                createReactElement("div",{},
                                                                    [
                                                                        createReactElement("span",{className: "property_title"},translationProps.publisher),
                                                                        createReactElement("span",{className: "property_value"},this.state.publisher)
                                                                    ]
                                                                ),
                                                                createReactElement("div",{},
                                                                    [
                                                                        createReactElement("span",{className: "property_title"},translationProps.status),
                                                                        createReactElement("span",{className: "property_value"},this.state.status)
                                                                    ]
                                                                )
                                                            ]
                                                        )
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
            )
        );
    }
});
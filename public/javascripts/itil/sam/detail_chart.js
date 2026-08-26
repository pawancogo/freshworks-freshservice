var available_license_count,chartSamData;
var utilisationOverview = createReactClass({
    componentDidMount: function() {
        chartSamData = [];
        available_license_count = this.props.licenses_purchased ? (this.props.licenses_purchased === "unlimited" ? (this.props.installation_count === 0 ? 10 : (this.props.installation_count*10)) : ((this.props.licenses_purchased - this.props.installation_count) < 0 ? 0 : (this.props.licenses_purchased - this.props.installation_count))) : 0;
        if(this.props.installation_count === 0 && available_license_count === 0){
            chartSamData.push({y: 25,color: "#F27D7F"});
            chartSamData.push({y: 100,color: "#5EC984"});
        }
        else{
            chartSamData.push({y: this.props.installation_count,color: "#F27D7F",name: translationProps.installs, isUnlimited: false});
            chartSamData.push({y: available_license_count,color: "#5EC984",name: translationProps.available, isUnlimited: (this.props.licenses_purchased ? (this.props.licenses_purchased === "unlimited" ? true : false) : false)});
        }
        chartSam = new Highcharts.Chart({
            chart: {
                renderTo: "utilisation_overview_chart",
                type: "pie",
                margin: 0,
                animation: {
                    duration: 3000
                }
            },
            title:{
                text: ""
            },
            credits: false,
            plotOptions: {
                pie: {
                    shadow: false,
                    cursor: "pointer",
                    borderWidth: 0
                },
                series: {
                    compare: "percent"
                }
            },
            tooltip: {
                formatter: function() {
                    if(this.point.options.isUnlimited){
                        return "<b>"+ this.point.name +"</b>: "+ translationProps.unlimited;
                    }
                    else{
                        return "<b>"+ this.point.name +"</b>: "+ this.y;
                    }
                },
                style: {
                    width: "100px"
                }
            }
        });
        this.callToFeedChartData();
    },
    callToFeedChartData: function(){
        if (document.readyState === "complete") {
            return this.feedChartData();
        }
        if (window.addEventListener) {
            window.addEventListener("load", this.feedChartData, false);
        } else if (window.attachEvent) {
            window.attachEvent("onload", this.feedChartData);
        }
    },
    feedChartData : function(){
        if(this.props.installation_count === 0 && available_license_count === 0){
            jQuery("#utilisation_overview_section,#user_spends_overview_section").addClass("blur_visuals");
            jQuery("#no-data-in-overview").removeClass("hide");
        }
        var samchartHWDim = jQuery("#SAM-chart-container").css("width").split("px")[0];
        samchartHWDim = (Number(samchartHWDim) > 115 ? "115" : samchartHWDim);
        chartSam.setSize(samchartHWDim,samchartHWDim,true);
        jQuery("#SAM_loadersam_chart").remove();
        chartSam.addSeries({
            data: chartSamData,
            size: "100%",
            innerSize: "65%",
            showInLegend: false,
            dataLabels: {
                enabled: false
            }
        });
    },
    render: function() {
        return (
            createReactElement("div",{id: "utilisation_overview_chart"})
        );
    }
});
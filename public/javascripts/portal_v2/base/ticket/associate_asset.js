function assoAssetInit(callBack) {
    new SideModalActions({
        data: {ticket_search_asset:FEATURES.ticket_search_asset},
        template: PARTIALS.associate_asset_model,
        ctx: null,
        initialFocus: 'associate-asset-title',
        trigger: document.getElementById('ticket-new-asso-asset-btn')
    })
    performServerCall({
        url: API_URLS.assets.list,
        type: 'GET'
    }).then(function (data) {
        if(data && data.length > 0){
            var htm = PARTIALS.associate_asset_trow({myasset:data});
            var $tbody = document.querySelector('#associteMyItemsTable tbody');
            $tbody.classList.remove('loading');
            jQuery($tbody).html(htm);
        }
        else {
            document.getElementById('associteMyItemsTable').classList.add("hide");
            document.getElementById('associte-my-asset-empty-img').classList.remove('hide');
        }
        selectDefault();

    }).then(function () {
        document.getElementById('associate-assets-submit').addEventListener('click', function() {
            var arr = getSelectedAsset();
            if (callBack) {
                callBack(arr);
            }
            document.getElementById('side-modal-close').click();
        });
        document.getElementById('associate-assets-cancel').addEventListener('click', function (e) {
            document.getElementById('side-modal-close').click();
        });

        var $checboxArr = document.getElementsByClassName('myAssetCheckbox');
        for(var i=0; i < $checboxArr.length; i++){
            var $inp = $checboxArr[i];
            $inp.addEventListener('change', function() {
                if(this.checked) {
                    this.setAttribute("aria-checked", true); 
                }else {
                    this.setAttribute("aria-checked", false); 
                }
                updateAssetCount();
            });
        }

        var $tableTr = document.getElementsByClassName('myAssetTr');
        for(var j=0; j < $tableTr.length; j++){
            var $tr =  $tableTr[j];
            $tr.addEventListener('click', function (e) {
                if(e.target.tagName === 'INPUT') 
                    return;
                this.querySelector('input').click();
            });
        }
        if(FEATURES.ticket_search_asset){
            new TabMenu(document.getElementById('associate-asset-tabs'));

            document.getElementById('asset-search-select').addEventListener('update', function (e) {
                var selectedVal = (jQuery(this).powerselect('value'));
                var htm = PARTIALS.associate_asset_trow({search:[selectedVal.obj]});
                document.querySelector("#associte-asset-search-table tbody").insertAdjacentHTML('beforeend', htm);
                document.getElementById('associte-asset-search-img-con').classList.add("hide");
                document.getElementById('associte-asset-search-table-con').classList.remove("hide");
                updateAssetCount();
                addEventRmvAsset();
                document.getElementById('asset-search-input').focus();
            });

            new PowerSelect({
                el: document.getElementById('asset-search-select'),
                placeholder: I18n.t("portal.assets.search", {
                    portal_name: PORTAL.name
                }),
                class: 'asset-search',
                inputId: 'asset-search-input',
                escapeMarkup: true,
                autocomplete: true,
                ajax: {
                    url: API_URLS.assets.all,
                    data: function (term) {
                        return {
                            search_term: term,
                            sort: 'name',
                            order: 'desc'
                        }
                    },
                    method: 'GET'
                },
                templateData: function (params) {
                    var result = [];
                    if (params.success && params.config_items.length){
                        var arrIds = getSelectedAsset(true);
                        var assID, htm;
                        params.config_items.map(function (item) {
                            assID = item.config_item.id;
                            htm = PARTIALS.associate_asset_trow({searchOption: item.config_item});
                            if(arrIds.indexOf(assID) === -1) { 
                                result.push({
                                    obj: item.config_item,
                                    val: assID,
                                    text: htm
                                });
                            };
                        });
                    }
                    return result;
                }
            });
            document.querySelector('#asset-search-select .power-select-trigger').insertAdjacentHTML( 'beforeend', '<label for="asset-search-select"><span class="ficon ficon-search" id="search-assets-icon"></span></label>');
            document.getElementById("asset-search-input").setAttribute("aria-label", I18n.t("portal.aria.asset_search"));
        }
        document.getElementById('associate-asset-title').focus();
    });

    function selectDefault() {
        var selectedAssets = document.querySelector('input[name="helpdesk_ticket[cmdb_requests_attributes][item_ids]"]').value;
        var table = document.getElementById('associteMyItemsTable');
        arrSelectedAssets = selectedAssets.split(',');

        arrSelectedAssets.forEach(function(assetId){
            var input = table.querySelector('[data-asset-id="' + assetId + '"]');
            if(input)
                input.checked = true;
        });
        var $selectedSrchAsset = document.querySelectorAll('#ticket-new-associate-asset-list li[data-asset-table="search"] button');
        var arrSrchAsset = [];
        if($selectedSrchAsset){
            var $btn;
            for(var i=0; i < $selectedSrchAsset.length; i++) {
                    $btn = $selectedSrchAsset[i];
                    if($btn){
                        arrSrchAsset.push({
                            id: $btn.getAttribute("data-asset-id"),
                            name: $btn.getAttribute("data-asset-name"),
                            asset_tag: $btn.getAttribute("data-asset-tag"),
                            ci_type_name: $btn.getAttribute("data-asset-type"),
                        });
                    }
            }
        }
        if(arrSrchAsset.length > 0){
            var htm = PARTIALS.associate_asset_trow({search:arrSrchAsset});
            jQuery("#associte-asset-search-table tbody").html(htm);
            document.getElementById("associte-asset-search-img-con").classList.add("hide");
            document.getElementById("associte-asset-search-table-con").classList.remove("hide");
            addEventRmvAsset();
        }
        updateAssetCount();
    };
}

function updateAssetCount() {
    getSelectedAsset(); // This will clear the duplicate between My Asset and Search Asset
    var myAssetcount = document.querySelectorAll('.myAssetCheckbox:checked').length;
    var searchAssetcount = document.querySelectorAll('#associte-asset-search-table tbody tr').length;
    !myAssetcount && (myAssetcount = 0);
    !searchAssetcount && (searchAssetcount = 0);
    var $myAssetCountSpan = document.getElementById("associate-my-assets-count");
    $myAssetCountSpan && ($myAssetCountSpan.innerText = myAssetcount);
    var $searchAssetCountSpan = document.getElementById("associate-search-assets-count")
    $searchAssetCountSpan && ($searchAssetCountSpan.innerText = searchAssetcount);
    var totalAsset = parseInt(myAssetcount + searchAssetcount);
    document.getElementById("associate-total-assets-count").innerText = totalAsset;
    if(totalAsset > 0){
        document.getElementById("associate-assets-submit").removeAttribute("disabled");
    }else{
        document.getElementById("associate-assets-submit").setAttribute("disabled", true);
    }
}

function getSelectedAsset(isIDsOnly){
    var arrIds = []
    var arr = [];
    var myAsset = document.querySelectorAll('#associteMyItemsTable tbody tr .checkbox:checked');
    var asset, assId;
    for(var i=0; i < myAsset.length; i++) {
        asset = myAsset[i];
        assId = parseInt(asset.getAttribute('data-asset-id'));
        if(arrIds.indexOf(assId) === -1){
            arr.push({
                id: assId,
                name: asset.getAttribute('data-asset-name')
            });
            arrIds.push(assId);
        }
    }
    var srchAsset = document.querySelectorAll("#associte-asset-search-table button");
    var ast, srchAssetId;
    for(var j=0; j < srchAsset.length; j++) {
        ast = srchAsset[j]
        srchAssetId = parseInt(ast.getAttribute('data-asset-id'));
        if(arrIds.indexOf(srchAssetId) === -1){
            arr.push({
                id  : srchAssetId,
                name: ast.getAttribute('data-asset-name'),
                tag : ast.getAttribute('data-asset-tag'),
                type : ast.getAttribute('data-asset-type'),
                table: "search"
            });
            arrIds.push(srchAssetId);
        }else {
            ast.click();
        }
    }
    return isIDsOnly ? arrIds : arr;
}

function addEventRmvAsset(){
    document.querySelectorAll("#associte-asset-search-table button").forEach(function($btn){
        var eventCallBack= function (e) {
            var assetId = this.getAttribute("data-asset-id")
            var $tr = document.getElementById("searchAssetTr_"+assetId);
            if(!$tr.nextElementSibling){
                document.getElementById("associate-assets-cancel").focus();
            }
            $tr && $tr.remove();
            var trLen = document.querySelectorAll("#associte-asset-search-table tbody tr").length;
            if (!trLen) {
                document.getElementById("associte-asset-search-img-con").classList.remove("hide");
                document.getElementById("associte-asset-search-table-con").classList.add("hide");
            }
            updateAssetCount();
        }
        $btn.addEventListener('click', eventCallBack);
    });
}
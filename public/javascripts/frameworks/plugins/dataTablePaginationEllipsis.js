/*
This is the custom pagination plugin for Datatable 1.9.4 version
using legacy HTML and CSS classes from will_paginate

Actual source code is taken from 
https://github.com/DataTables/Plugins/blob/master/pagination/ellipses.js

and pagination logic is modified based on Datatable 1.10.7 version

Usage: 

    $('#example').dataTable({
        'sPaginationType': 'ellipses',
        'iShowPages': 10, // no.of pagiantion items to show. optional, default is 10 
        'sDom': '<"table_top_paging">itpr', // To show additional prev/next buttons on top, pass "table_top_paging" class. optional
    });
*/

(function ($){
    $.extend($.fn.dataTableExt.oStdClasses, {
        'sPageEllipsis': 'paginate_ellipsis',
        'sPageNumber': 'paginate_number',
        'sPageNumbers': 'paginate_numbers'
    });

    $.fn.dataTableExt.oPagination.ellipses = {
        'oDefaults': {
            'iShowPages': 10
        },
        'fnClickHandler': function(e) {
            var fnCallbackDraw = e.data.fnCallbackDraw,
                oSettings = e.data.oSettings,
                sPage = e.data.sPage;

            if ($(this).hasClass('disabled')) {
                return false;
            }

            oSettings.oApi._fnPageChange(oSettings, sPage);
            fnCallbackDraw(oSettings);

            return true;
        },
        // fnInit is called once for each instance of pager
        'fnInit': function(oSettings, nPager, fnCallbackDraw) {
            var oClasses = oSettings.oClasses,
                oLang = oSettings.oLanguage.oPaginate,
                that = this;

            var iShowPages = oSettings.oInit.iShowPages || this.oDefaults.iShowPages,
                iShowPagesHalf = Math.floor(iShowPages / 2);

            $.extend(oSettings, {
                _iShowPages: iShowPages,
                _iShowPagesHalf: iShowPagesHalf,
            });

            // TODO [CLEANUP_CLASSIC_UI]: Remove the flag check when classic UI is sunset
            // Check if modern UI mode is enabled
            var isModernUI = (typeof window.mode !== 'undefined' && window.mode === 'modern-ui');
            var previousText = isModernUI ? '' : oLang.sPrevious;
            var nextText = isModernUI ? '' : oLang.sNext;
            
            var oPrevious = $('<a class="' + oClasses.sPageButton + ' ' + ' prev_page ' + oClasses.sPagePrevious + '"><i class="ficon-chevron-previous"></i>' + previousText + '</a>'),
                oNumbers = $('<div class="' + oClasses.sPageNumbers + '"></div>'),
                oNext = $('<a class="' + oClasses.sPageButton + ' ' + ' next_page ' + oClasses.sPageNext + '">' + nextText + '<i class="ficon-chevron-next"></i></a>');

            oPrevious.click({ 'fnCallbackDraw': fnCallbackDraw, 'oSettings': oSettings, 'sPage': 'previous' }, that.fnClickHandler);
            oNext.click({ 'fnCallbackDraw': fnCallbackDraw, 'oSettings': oSettings, 'sPage': 'next' }, that.fnClickHandler);

            // Draw 
            $(nPager).append('<div class="toolbar"><div class="toolbar_pagination_full"></div></div>');
            $(nPager).find('.toolbar_pagination_full').append(oPrevious, oNumbers, oNext);

            // Top nav
            if(oSettings.sDom.indexOf('table_top_paging')){
                nPrevious = $('<span class="prev_page btn '+oClasses.sPagePrevious+'"><i class="ficon-chevron-previous"></i></span>');
                nNext = $('<span class="next_page btn '+oClasses.sPageNext+'"><i class="ficon-chevron-next"></i></span>');
                nPrevious.click({ 'fnCallbackDraw': fnCallbackDraw, 'oSettings': oSettings, 'sPage': 'previous' }, that.fnClickHandler);
                nNext.click({ 'fnCallbackDraw': fnCallbackDraw, 'oSettings': oSettings, 'sPage': 'next' }, that.fnClickHandler);

                jQuery(oSettings.nTableWrapper).find('.table_top_paging').addClass('btn-group').append(nPrevious, nNext);
            }
        },
        // fnUpdate is only called once while table is rendered
        'fnUpdate': function(oSettings, fnCallbackDraw) {
            var oClasses = oSettings.oClasses,
                that = this;

            var tableWrapper = oSettings.nTableWrapper;

            // Update stateful properties
            this.fnUpdateState(oSettings);

            if (oSettings._iCurrentPage === 1) {
                $('.' + oClasses.sPagePrevious, tableWrapper).addClass('disabled');
            } else {
                $('.' + oClasses.sPagePrevious, tableWrapper).removeClass('disabled');
            }

            if (oSettings._iTotalPages === 0 || oSettings._iCurrentPage === oSettings._iTotalPages) {
                $('.' + oClasses.sPageNext, tableWrapper).addClass('disabled');
            } else {
                $('.' + oClasses.sPageNext, tableWrapper).removeClass('disabled');
            }

            var i, oNumber, oNumbers = $('.' + oClasses.sPageNumbers, tableWrapper);

            oNumbers.html('');

            // generating numbers html code
            var page_numbers = this.fnNumbers(oSettings);

            for(var i = 1; i < page_numbers.length; i++){
            	if (oSettings._iCurrentPage === page_numbers[i]) {
                    oNumber = $('<span class="current">' + page_numbers[i] + '</span>');
                }
                else if( page_numbers[i] == "ellipses"){
                    oNumber = $('<span class="gap">...</span>');
                } else {
                	oNumber = $('<a class="' + oClasses.sPageButton + ' ' + oClasses.sPageNumber + '" rel="next">' + page_numbers[i] + '</a>');
                    oNumber.click({ 'fnCallbackDraw': fnCallbackDraw, 'oSettings': oSettings, 'sPage': page_numbers[i] - 1 }, that.fnClickHandler);
                }
                oNumbers.append(oNumber);
            }
        },

        'fnUpdateState': function(oSettings) {
            var iCurrentPage = Math.ceil((oSettings._iDisplayStart + 1) / oSettings._iDisplayLength),
                iTotalPages = Math.ceil(oSettings.fnRecordsDisplay() / oSettings._iDisplayLength);

            $.extend(oSettings, {
                _iCurrentPage: iCurrentPage,
                _iTotalPages: iTotalPages
            });
        },

        // entirely taken from jquery.dataTables-1.10.7.js
        'fnRange': function ( len, start ){
    		var out = [];
    		var end;
    	
    		if ( start === undefined ) {
    			start = 0;
    			end = len;
    		}
    		else {
    			end = start;
    			start = len;
    		}
    	
    		for ( var i=start ; i<end ; i++ ) {
    			out.push( i );
    		}
    	
    		return out;
    	},

        // customised from jquery.dataTables-1.10.7.js
    	'fnNumbers': function (oSettings) {
    		var
    			numbers = [],
    			buttons = oSettings._iShowPages,
    			half = oSettings._iShowPagesHalf,
    			page = oSettings._iCurrentPage,
    			pages = oSettings._iTotalPages + 1;
    	
    		if ( pages <= buttons ) {
    			numbers = this.fnRange( 0, pages );
    		}
    		else if ( page <= half ) {
    			numbers = this.fnRange( 0, buttons-2 );
    			numbers.push( 'ellipses' );
                numbers.push( pages-2 );
    			numbers.push( pages-1 );
    		}
    		else if ( page >= pages - 1 - half ) {
    			numbers = this.fnRange( pages-(buttons-2), pages );
    			numbers.splice( 0, 0, 'ellipses' ); // no unshift in ie6
    			numbers.splice( 0, 0, 0, 1, 2 );
    		}
    		else {
    			numbers = this.fnRange( page-half+2, page+half-1 );
    			numbers.push( 'ellipses' );
    			numbers.push( pages-2 );
    			numbers.push( pages-1 );
    			numbers.splice( 0, 0, 'ellipses' );
    			numbers.splice( 0, 0, 0, 1, 2 );
    		}
    		return numbers;
    	}
    };
}(jQuery));
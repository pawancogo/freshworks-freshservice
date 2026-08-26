/**
 * PDFViewerComponent
 * 
 * This component is responsible for rendering and managing a PDF viewer in the application.
 * It uses the PDF.js library to load and render PDF documents. The component provides 
 * functionality for navigating through pages, dynamically loading PDF content, and handling 
 * user interactions such as scrolling and page selection.
 * 
 * ## Features
 * 
 * - Dynamically loads and renders PDF pages using PDF.js.
 * - Allows navigation between pages using input or scroll.
 * - Displays the total number of pages and the current page number.
 * - Handles user interactions such as showing/hiding page controls and scrolling to specific pages.
 * 
 * ## Arguments
 * 
 * - `@url` (String): The URL of the PDF document to be loaded.
 * - `@afterPdfLoaded` (Function, optional): Callback function to be executed after the PDF is successfully rendered.
 * - `@afterPdfFetchSuccess` (Function, optional): Callback function to be executed after the PDF is successfully fetched.
 * - `@afterPdfFetchFailure` (Function, optional): Callback function to be executed if the PDF fails to fetch.
 * 
 * Example:
 * 
 * ```hbs
 * <UiComponents::PdfViewer 
 *   @url="path/to/pdf/document.pdf" 
 *   @afterPdfLoaded={{this.onPdfLoadSuccess}} 
 *   @afterPdfFetchSuccess={{this.onPdfFetchSuccess}} 
 *   @afterPdfFetchFailure={{this.onPdfLoadFailure}} 
 * />
 * ```
 */

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { debounce, cancel } from '@ember/runloop';
import { inject as service } from '@ember/service';

import injectScripts from 'freshservice/utils/inject-scripts';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import ENV from 'freshservice/config/environment';

export default class PDFViewerComponent extends Component {

	@service intl;
	@service flashMessages;

	pdfjsLib;
	numOfPagesLoaded = 0;
	options = { scale: 3 };
	userPageNumInput;
	hidePageControlsDebounce;
	progmaticScroll = false;
	pdfViewerContainerElm;
	pdfViewerElm;
	pdfDoc;

	@tracked currentPageNum = 1;
	@tracked totalPages = 0;
	@tracked areAllPagesLoaded = false;
	@tracked showPageControls = true;

	@action
	onWrapperElementInsert(element) {
		this.pdfViewerContainerElm = element.querySelector('.pdfjs-pdf-viewer-container');
		this.pdfViewerElm = this.pdfViewerContainerElm.querySelector('.pdfjs-pdf-viewer');
		// Does the initial PDF load
		this.onUrlChange();
	}

	// On pdf url change reinitialize the data and load the new pdf 
	@action
	onUrlChange() {
		this.initializeData();
		this.loadPDF();
	}

	initializeData() {
		this.numOfPagesLoaded = 0;
		this.totalPages = 0;
		this.currentPageNum = 1;
		this.areAllPagesLoaded = false;
		this.showPageControls = true
	}

	@action
	loadPDF() {
		const url = this.args.url;
		if(!window.pdfjsLib) {
			injectScripts({ src: '/a/assets/external-js/pdf.js' }).then(()=>{
				this.pdfjsLib = window.pdfjsLib;
				this.pdfjsLib.GlobalWorkerOptions.workerSrc = '/a/assets/external-js/pdf.worker.js';
				this.renderPDF(url);
			});
		} else {
			this.pdfjsLib = window.pdfjsLib;
			this.renderPDF(url);
		}
	}

	// Fetches the pdf and renders page by page
	async renderPDF(url) {
		let documentOptions = url;
		const isTestEnvironment = (ENV.environment === 'test' && typeof url === 'string');
		if(isTestEnvironment) {
			/*
			* In the test environment, we fetch the PDF as JSON (e.g. { data: <PDF_DATA> }) and use an API URL,
			* because Pretender (via Mirage) replaces fetch with XMLHttpRequest, which doesn’t support ReadableStream
			* or the body property required for PDF rendering.
			*/
			documentOptions = await (await fetch(url)).json();
		}
		try {
			const pdfDoc = await this.pdfjsLib.getDocument(documentOptions).promise;
			this.pdfDoc = pdfDoc;
			this.totalPages = pdfDoc.numPages;
			this.args.afterPdfFetchSuccess?.();
		} catch {
			this.args.afterPdfFetchFailure?.();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	onPageContainerReady(element, pageNum) {
		const num  = pageNum[0];
		this.pdfDoc.getPage(num).then((page)=>{ 
			this.renderPage(page, num);
		});
	}

	@action
	onDragOver(event) {
		this.args.onDragOver?.(event);
	}

	@action
	onDragLeave(event) {
		this.args.onDragLeave?.(event);
	}

	@action
	onDrop(event) {
		this.args.onDrop?.(event);
	}
	
	// Renders pdf page
	renderPage(page, num) {
		const viewport = page.getViewport({scale: this.options.scale});
		const canvas = this.pdfViewerElm.querySelector(`#pdf-page-${num} canvas`);
		const ctx = canvas.getContext('2d');
		const renderContext = {
		  canvasContext: ctx,
		  viewport: viewport
		};
		canvas.height = viewport.height;
		canvas.width = viewport.width;
		// Store original dimensions for other components to use
		canvas.dataset.pdfWidth = viewport.width / this.options.scale;
		canvas.dataset.pdfHeight = viewport.height / this.options.scale;
		
		// Wait for page rendering to finish
		page.render(renderContext).promise.then(() => {
			++this.numOfPagesLoaded;
			this.areAllPagesLoaded = this.checkAreAllPagesAreLoaded();
			if(this.areAllPagesLoaded) {
				this.args.afterPdfLoaded?.();
			}
		});
	}

	checkAreAllPagesAreLoaded() {
		return this.numOfPagesLoaded === this.totalPages;
	}

	// Hides page controls after some milliseconds
	@action
	onHidePageControls() {
		this.hidePageControlsDebounce = debounce(this, this.hidePageControls, 4000);
	}

	// Displays the page controls and cancels any existing timeout that would hide them.
	@action
	onShowPageControls() {
		cancel(this.hidePageControlsDebounce);
		this.showPageControls = true;
	}

	hidePageControls() {
		this.showPageControls = false;
	}

	// Handles user input in the page number field by removing non-numeric characters 
	// and updating both the internal state and the input field with the cleaned value.
	@action
	pageNumInput(event) {
		this.userPageNumInput = event.target.value.replace(/\D/g, ''); // Remove any non-numeric input
		event.target.value = this.userPageNumInput;
		// Show page controls on input change, if it's not already visible
		this.onShowPageControls();
	}

	// Navigates to the entered page number on pressing Enter.
	@action
	pageNumkeyPressed(event) {
		let key = event.which || event.keyCode;
		if(key === keyStrokes.ENTER) {
			this.showSelectedPage(this.userPageNumInput, event);
		}
	}

	// Navigates to the entered page number on input change event.
	@action
	pageNumChange(event) {
		this.showSelectedPage(event.target.value, event);
	}

	// If the user given number is within the pdf pages number, show the corresponding page, else reset to current visible page number 
	showSelectedPage(pageNum, event) {
		if(pageNum > 0 && pageNum <= this.totalPages) {
			this.currentPageNum = pageNum;
			this.pdfViewerElm.querySelector('#pdf-page-'+pageNum).scrollIntoView();
			this.progmaticScroll = true;
		} else {
			event.target.value = this.currentPageNum;
		}
	}

	// Debounces the page scroll and shows page controles immidiately on scroll
	@action
	handlePdfPageScroll() {
		// Ignore scroll event if it's triggered programmatically (e.g., via page number input)
		// since the current page number doesn't need to be recalculated.
		if(this.progmaticScroll) {
			this.progmaticScroll = false;
		} else {
			this.showPageControls = true;
			this.areAllPagesLoaded && debounce(this, this.onPageScroll, 100);
		}
	}


	// Finds the most visible page and updates it as the current page number.
	onPageScroll() {
		const mostVisiblePage = this.getMostVisibleElement();
		if (mostVisiblePage) {
			this.currentPageNum = mostVisiblePage.dataset.page;
		}
		this.hidePageControlsDebounce = debounce(this, this.hidePageControls, 2000);
	}

	// Returns the most prominently visible page within the PDF container during scroll
	getMostVisibleElement() {
		const containerRect = this.pdfViewerContainerElm.getBoundingClientRect();
		let maxVisibleHeight = 0;
		let mostVisibleElement = null;

		this.pdfViewerContainerElm.querySelectorAll('.pdf-page-container').forEach((child) => {
			const childRect = child.getBoundingClientRect();
			// Calculate how much of the height is visible inside the container
			const visibleHeight = Math.min(childRect.bottom, containerRect.bottom) - Math.max(childRect.top, containerRect.top);

			// Ensure visibility is positive
			if (visibleHeight > maxVisibleHeight) {
				maxVisibleHeight = visibleHeight;
				mostVisibleElement = child;
			}
		});

		return mostVisibleElement;
	}
}

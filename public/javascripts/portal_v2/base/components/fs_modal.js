
/**
 * MODULE : FS MODAL (without jQuery)
 * 
 * @author: Aseem Aishwarya <aseem.aishwarya@freshworks.com>
 */

/**
 * Class: FSModal
 * This Class can be used to create modals across the portal
 * 
 * @param {*} options 
 *      title               (String)    Modal Header Title
 *      submit_label:       (String)    Label for the primary button in the modal
 *      cancel_label:       (String)    Label for the secondary button in the modal  
 *      hide_submit_button: (Boolean)   Set true to hide Primary Button for the modal
 *      hide_cancel_button: (Boolean)   Set true to hide Secondary Button for the modal
 *      submit_callback     (Function)  Callback function on click on primary modal button
 *      cancel_callback:    (Function)  Callback function on click on secondary modal button
 *      template:           (String)    HTML Template String to be rendered as the modal body
 *      template_str:       (String)    HBS Partial to be rendered as the modal body
 *      modal_width:        (String)    Width of Modal wit respect to body
 *      modal_class:        (String)    Additional Class for Modal
 * 
 * Note: 
 *      1. Either of "template" or "template_str" is mandatory while initializing the modal
 *      2. Secondary button will close the modal on click event by default, whereas primary button events have to be handled in callbacks
 * 
 * Public Functions: (Will be available as the return object of FSModal Initialization)
 *      show:   To show an already initialized modal - This will always show the last initialized modal.
 *      hide:   To hide the modal
 * 
 * Example:
 *      var myModal = FSModal({
 *          title:"My Modal Header", 
 *          template_str:"My body will go here",
 *          submit_label: "Save",
 *          submit_callback: function(){
 *              console.log("My Modal Primary Button was clicked");
 *              myModal.hide();
 *          }
 *      });
*/

var FSModal = function(options){
  this.title = options.title || "";
  this.submit_label = options.submit_label || I18n.t("portal.submit");
  this.cancel_label = options.cancel_label || I18n.t("portal.cancel");
  this.hide_submit_button = options.hide_submit_button || false;
  this.hide_cancel_button = options.hide_cancel_button || false;
  this.submit_callback = options.submit_callback || function(){};
  this.cancel_callback = options.cancel_callback || function(){};
  this.template = options.template;
  this.template_str = options.template_str;
  this.template_data = options.template_data || {};
  this.modal_width = options.modal_width;
  this.modal_class = options.modal_class;

  function init(){
      this.container = createDOMEle();
      renderTemplate();
      attachEvents();
      show();
  }
  function createDOMEle(){
      var ele = document.getElementById("fs-modal") || false;
      this.backdrop = document.getElementById("fs-modal-backdrop") || false;
      if(!ele){
          ele = document.createElement("div", {
              role: "modal"
          });
          ele.setAttribute("id", "fs-modal");
          ele.setAttribute("tabindex", "0");
          ele.setAttribute("role", "dialog");
          ele.setAttribute("aria-modal", "true");
          ele.setAttribute("aria-labelledby", "modal-header-id");
          ele.setAttribute("aria-describedby","modal-body");
          if(this.modal_width){
              ele.style.width = this.modal_width;
          }
          if(this.modal_class){
              ele.classList.add(this.modal_class);
          }
          document.body.appendChild(ele);
      }
      if(!this.backdrop){
          this.backdrop = document.createElement("div");
          this.backdrop.id = "fs-modal-backdrop";
          document.body.appendChild(this.backdrop);
      }
      return ele;
  }
  function renderTemplate(){
      var template = PARTIALS.fs_modal({
          title: this.title,
          hide_submit_button: this.hide_submit_button,
          hide_cancel_button: this.hide_cancel_button,
          submit_label: this.submit_label,
          cancel_label: this.cancel_label,
          template_str: this.template_str,
          template_data: this.template_data,
          template: this.template
      });
      this.container.innerHTML = template;
  }
  function attachEvents(){
      var $footer = this.container.querySelectorAll(".modal-footer")[0];
      var cancel_callback = this.cancel_callback;
      var submit_callback = this.submit_callback;
      $footer.querySelectorAll(".cancel-button")[0] && $footer.querySelectorAll(".cancel-button")[0].addEventListener("click", function(){
          hide();cancel_callback.call();
      });
      $footer.querySelectorAll(".submit-button")[0] && $footer.querySelectorAll(".submit-button")[0].addEventListener("click", submit_callback);
      //Trap keyboard events within modal
      var firstFocusableEl = this.container;
      var lastFocusableEl = $footer.querySelectorAll(".submit-button")[0] || $footer.querySelectorAll(".cancel-button")[0] || $footer;
      if(this.hide_submit_button && this.hide_cancel_button){
          $footer.tabIndex = "0";
      }
      this.container.addEventListener('keydown', function(e) {
          if (e.key === 'Tab' || e.keyCode === 9) {
              if ( e.shiftKey ) /* shift + tab */ {
                  if (document.activeElement === firstFocusableEl) {
                      lastFocusableEl.focus();
                      e.preventDefault();
                  }
              } else /* tab */ {
                  if (document.activeElement === lastFocusableEl) {
                      firstFocusableEl.focus();
                      e.preventDefault();
                  }
              }
          }
          if(e.keyCode === 27){
              hide();
              e.preventDefault();
          }
      });
      this.backdrop.addEventListener("click", function(e){
          this.container.focus();e.preventDefault();
      }.bind(this));
      document.addEventListener(FSEVENTS.PAGECHANGE, destroy, true);
  }
  function destroy(){
      var $modal = document.getElementById("fs-modal");
      if($modal){
          $modal.remove();
          document.getElementById("fs-modal-backdrop").remove();
      }
      document.removeEventListener(FSEVENTS.PAGECHANGE, destroy, true);
  }
  function show(){
      this.currActiveEle = document.activeElement;
      this.container.style.display = "block";
      this.backdrop.style.display = "block";
      this.container.focus();
      document.body.classList.add("modal-open")
      triggerFSEvent({ event: FSEVENTS.MODALOPEN });
  }
  function hide(){
      this.container.style.display = "none";
      this.backdrop.style.display = "none";
      this.currActiveEle.focus();
      document.body.classList.remove("modal-open")
      triggerFSEvent({ event: FSEVENTS.MODALCLOSE });
  }
  init();
  return {
      show: show.bind(this),
      hide: hide.bind(this)
  }
}
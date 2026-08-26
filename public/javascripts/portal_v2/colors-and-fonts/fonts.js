function resetIframe(){
    window.removeEventListener('beforeunload', resetIframe); 
    window.parent.postMessage({
        action: "resetIframe"
    })
};
window.addEventListener('beforeunload', resetIframe);

window.addEventListener('message', function(event) {
    var data = event.data;
    var updateAction = fontsUpdateActions[data.type];
    updateAction && updateAction(data);
});

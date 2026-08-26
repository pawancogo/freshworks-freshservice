(function(){
    fontsUpdateActions = {
        setCssVariable: function(data){
            document.querySelector(':root').style.setProperty(data.key, data.value);
        }
    }
})()
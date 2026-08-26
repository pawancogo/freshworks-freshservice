var changeAutoRefreshRtsUtils = {

    createRtsInstance: function (arInstance, rtsConfig, onConnectCallback) {
        return new RTS({
            accId: rtsConfig.rtsAccountId,
            userId: rtsConfig.userId,
            origin: rtsConfig.rtsUrl,
            token: rtsConfig.rtsToken,
            serviceId: 'freshservice',
            onConnect: onConnectCallback.bind(arInstance),
            debug: arInstance.debug
        });
    },

    logError: function (err, message) {
        message = message || "Error connecting RTS";
        console.log(message, err);
    }
};

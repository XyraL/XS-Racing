(() => {
    const root = document.getElementById('hub');
    const frame = document.getElementById('hub-frame');

    XR.on('hub:open', () => {
        const preview = typeof GetParentResourceName !== 'function' ? '&mock=1' : '';
        frame.src = `hub/index.html?res=${encodeURIComponent(window.resourceName)}&full=1${preview}&t=${Date.now()}`;
        root.classList.remove('hidden');
    });

    XR.on('hub:close', () => {
        root.classList.add('hidden');
        frame.src = 'about:blank';
    });

    window.addEventListener('message', (event) => {
        if (event.source === frame.contentWindow && event.data === 'hub:escape') XR.closeApp('hub');
    });
})();

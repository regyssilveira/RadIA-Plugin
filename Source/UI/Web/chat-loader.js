(() => {
  const chatScript = document.createElement('script');
  chatScript.src = 'chat.js?v=' + Date.now();
  document.body.appendChild(chatScript);
})();

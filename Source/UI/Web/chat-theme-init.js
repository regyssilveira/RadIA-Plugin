(() => {
  const initialTheme = new globalThis.URLSearchParams(globalThis.location.search).get('theme');
  const theme = ['light', 'dark'].includes(initialTheme) ? initialTheme : 'light';
  document.documentElement.className = theme + '-theme';
  if (document.body) document.body.className = theme + '-theme';
})();

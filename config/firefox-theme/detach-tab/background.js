async function detachCurrentTab() {
  const active = await browser.tabs.query({ active: true, currentWindow: true });
  const tab = active[0];
  if (!tab || tab.id == null || tab.windowId == null) return;

  const siblings = await browser.tabs.query({ windowId: tab.windowId });
  if (siblings.length < 2) return;

  await browser.windows.create({ tabId: tab.id });
}

browser.commands.onCommand.addListener((command) => {
  if (command === "detach-tab") detachCurrentTab();
});

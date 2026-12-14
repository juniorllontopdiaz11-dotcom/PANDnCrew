'use strict';
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('equipo', {
  load: () => ipcRenderer.invoke('load'),
  onEvents: (cb) => ipcRenderer.on('events-changed', () => cb()),
  setMode: (m) => ipcRenderer.invoke('set-mode', m),
  hide: () => ipcRenderer.invoke('hide'),
  resizeBy: (dx, dy) => ipcRenderer.invoke('resize-by', dx, dy),
  setOpacity: (v) => ipcRenderer.invoke('set-opacity', v)
});

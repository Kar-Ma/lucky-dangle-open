/**
 * Rank the likely Lucky Dangle desktop installer from browser platform hints.
 * The result is advisory: callers must keep the alternate installer reachable.
 */
export function detectDownloadPlatform({
  userAgentDataPlatform = '',
  platform = '',
  userAgent = '',
  maxTouchPoints = 0,
} = {}) {
  const signal = `${userAgentDataPlatform} ${platform} ${userAgent}`;
  const mobileUA = /Android|iPhone|iPad|iPod/i.test(userAgent);
  const iPadUsingDesktopUA = Number(maxTouchPoints) > 1 && /Mac/i.test(signal);

  if (mobileUA || iPadUsingDesktopUA) return 'mobile';
  if (/Windows|Win32|Win64/i.test(signal)) return 'windows';
  if (/macOS|Macintosh|MacIntel|Mac OS/i.test(signal)) return 'mac';
  return 'unknown';
}

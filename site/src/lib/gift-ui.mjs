export async function giftRequest(data) {
  const response = await fetch('/api/gift', { method: 'POST',
    headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) });
  const result = await response.json();
  if (!response.ok) throw new Error(result.error || 'Please try again.');
  return result;
}

export function showStatus(text) {
  document.getElementById('status').textContent = text;
}

export async function shareGift(url, useShareSheet = true) {
  try {
    if (useShareSheet && navigator.share) {
      await navigator.share({ title: 'Gift Lucky Dangle', url });
    } else {
      await navigator.clipboard.writeText(url);
      showStatus('Gift link copied.');
    }
  } catch (error) {
    if (error.name === 'AbortError') return;
    const field = document.getElementById('gift-url');
    field.hidden = false;
    field.value = url;
    field.select();
    showStatus('Copy the selected link to share your gift.');
  }
}

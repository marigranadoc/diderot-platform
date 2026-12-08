const catalogKeyPattern = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const shopKeyPattern = /^shop:([a-z0-9][a-z0-9-]{1,48}[a-z0-9]):([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})$/;

export function shopFavoriteKey(shopSlug: string, itemId: string) {
  return `shop:${shopSlug}:${itemId}`;
}

export function parseShopFavoriteKey(key: string) {
  const match = shopKeyPattern.exec(key);
  return match ? {shop_slug: match[1], item_id: match[2]} : null;
}

export function isFavoriteKey(key: unknown): key is string {
  return typeof key === 'string' && key.length <= 120 && (catalogKeyPattern.test(key) || shopKeyPattern.test(key));
}

export const GUEST_FAVORITES_KEY = 'diderot:guest-favorites:v1';
export const GUEST_FAVORITES_CHANGED = 'diderot:guest-favorites-changed';

// This device's guest selection is independent of every authenticated account.
// Version the payload so a future format is never silently interpreted as this one.
export function readGuestFavorites(): {slugs: string[]; damaged: boolean} {
  const raw = window.localStorage.getItem(GUEST_FAVORITES_KEY);
  if (raw === null) return {slugs: [], damaged: false};
  try {
    const value: unknown = JSON.parse(raw);
    if (!value || typeof value !== 'object' || !('version' in value) || value.version !== 1 ||
        !('slugs' in value) || !Array.isArray(value.slugs) || value.slugs.length > 500 ||
        !value.slugs.every((slug: unknown) => isFavoriteKey(slug))) {
      return {slugs: [], damaged: true};
    }
    return {slugs: [...new Set(value.slugs as string[])], damaged: false};
  } catch {
    return {slugs: [], damaged: true};
  }
}

export function toggleGuestFavorite(slug: string): string[] {
  // Read immediately before the write, rather than replacing another tab's list
  // using this component's potentially stale render state.
  const {slugs} = readGuestFavorites();
  const next = slugs.includes(slug) ? slugs.filter(item => item !== slug) : [...slugs, slug];
  if (!isFavoriteKey(slug) || next.length > 500) throw new Error('Invalid guest favorite selection');
  writeGuestFavorites(next);
  return next;
}

export function removeImportedGuestFavorites(imported: string[]) {
  const {slugs, damaged} = readGuestFavorites();
  if (damaged) return;
  const transferred = new Set(imported);
  writeGuestFavorites(slugs.filter(key => !transferred.has(key)));
}

function writeGuestFavorites(slugs: string[]) {
  window.localStorage.setItem(GUEST_FAVORITES_KEY, JSON.stringify({version: 1, slugs}));
  window.dispatchEvent(new Event(GUEST_FAVORITES_CHANGED));
}

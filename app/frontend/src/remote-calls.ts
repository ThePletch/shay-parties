function setHidden(id: string, hidden: boolean): void {
  const element = document.getElementById(id);
  if (element) {
    element.hidden = hidden;
  }
}

export async function withFetchProgressIndicator<T>(wrapped: () => Promise<T>) {
  const fetchSpinnerTimeout = setTimeout(() => setHidden('fetch-in-progress', false), 500);
  try {
    setHidden('fetch-error', true);
    return await wrapped();
  } catch (e) {
    setHidden('fetch-error', false);
    throw e;
  } finally {
    clearTimeout(fetchSpinnerTimeout);
    setHidden('fetch-in-progress', true);
  }
}

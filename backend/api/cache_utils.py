import hashlib
from django.core.cache import cache

_CATALOG_VERSION_KEY = 'nishan_catalog_cache_version'
_CONFIG_VERSION_KEY = 'nishan_config_cache_version'
_PROMOS_CACHE_KEY = 'active_promotions_list'


def get_catalog_version():
    ver = cache.get(_CATALOG_VERSION_KEY)
    if ver is None:
        ver = 1
        cache.set(_CATALOG_VERSION_KEY, ver, timeout=None)
    return ver


def bump_catalog_version():
    cache.delete(_PROMOS_CACHE_KEY)
    try:
        return cache.incr(_CATALOG_VERSION_KEY)
    except ValueError:
        ver = get_catalog_version() + 1
        cache.set(_CATALOG_VERSION_KEY, ver, timeout=None)
        return ver


def get_config_version():
    ver = cache.get(_CONFIG_VERSION_KEY)
    if ver is None:
        ver = 1
        cache.set(_CONFIG_VERSION_KEY, ver, timeout=None)
    return ver


def bump_config_version():
    try:
        return cache.incr(_CONFIG_VERSION_KEY)
    except ValueError:
        ver = get_config_version() + 1
        cache.set(_CONFIG_VERSION_KEY, ver, timeout=None)
        return ver


def append_media_version(url, field):
    """Append a deploy-stable content hash query param instead of volatile container mtime."""
    if not url or not field:
        return url
    field_name = getattr(field, 'name', '') or ''
    if not field_name:
        return url
    cache_key = f'media_ver_hash:{field_name}'
    digest = cache.get(cache_key)
    if digest is None:
        try:
            local_path = field.path
            with open(local_path, 'rb') as fh:
                digest = hashlib.md5(fh.read()).hexdigest()[:10]
        except Exception:
            digest = ''
        cache.set(cache_key, digest, timeout=3600)
    if not digest:
        return url
    sep = '?' if '?' not in url else '&'
    return f'{url}{sep}v={digest}'

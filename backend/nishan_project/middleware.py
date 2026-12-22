class SecurityHeadersMiddleware:
    """
    Adds defense-in-depth HTTP security headers:
    - Content-Security-Policy (CSP) + frame-ancestors 'none'
    - X-Content-Type-Options: nosniff
    - Referrer-Policy: strict-origin-when-cross-origin
    - Permissions-Policy (restricts sensitive browser APIs)
    - X-Frame-Options: DENY
    """

    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        response = self.get_response(request)
        if (request.path.startswith('/media/') or request.path.startswith('/static/')) and response.status_code == 200:
            response.setdefault('Cache-Control', 'public, max-age=86400')
        response.setdefault('X-Content-Type-Options', 'nosniff')
        response.setdefault('X-Frame-Options', 'DENY')
        response.setdefault('Referrer-Policy', 'strict-origin-when-cross-origin')
        response.setdefault('Permissions-Policy', 'geolocation=(), microphone=(), camera=()')
        if request.path.startswith('/api/'):
            response.setdefault('Content-Security-Policy', "default-src 'none'; frame-ancestors 'none'")
        else:
            response.setdefault(
                'Content-Security-Policy',
                "default-src 'self' https:; "
                "script-src 'self' 'unsafe-inline' 'unsafe-eval' https:; "
                "style-src 'self' 'unsafe-inline' https:; "
                "img-src 'self' data: blob: https:; "
                "font-src 'self' data: https:; "
                "connect-src 'self' https:; "
                "frame-ancestors 'none'; "
                "base-uri 'self';"
            )
        return response

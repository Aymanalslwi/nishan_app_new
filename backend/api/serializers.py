from rest_framework import serializers
from .models import User, Game, Transaction, AdView, Setting, Category, Package, DailyRewardProgress, PointLedger
import os


class UserSerializer(serializers.ModelSerializer):
    daily_progress = serializers.SerializerMethodField()
    avatar_url = serializers.SerializerMethodField()
    nishan_id = serializers.SerializerMethodField()
    has_used_promo_code = serializers.SerializerMethodField()

    class Meta:
        model = User
        # Expose points (integer) instead of balance (dollars)
        fields = ['id', 'nishan_id', 'username', 'email', 'phone_number', 'country', 'is_verified', 'points', 'is_admin', 'created_at', 'last_login', 'avatar_url', 'daily_progress', 'registration_source', 'has_used_promo_code']

    def get_has_used_promo_code(self, obj):
        from .models import PromoCodeUsage
        return PromoCodeUsage.objects.filter(user=obj).exists()

    def get_nishan_id(self, obj):
        return obj.account_id if obj.account_id else str(10000000 + obj.id)

    def get_daily_progress(self, obj):
        from datetime import date
        progress, created = DailyRewardProgress.objects.get_or_create(user=obj, date=date.today())
        return DailyRewardProgressSerializer(progress).data

    def get_avatar_url(self, obj):
        request = self.context.get('request') if hasattr(self, 'context') else None
        avatar = getattr(obj, 'avatar', None)
        if not avatar:
            return None
        try:
            url = avatar.url
            try:
                local_path = avatar.path
                mtime = int(os.path.getmtime(local_path))
                sep = '?' if '?' not in url else '&'
                url_with_v = f"{url}{sep}v={mtime}"
            except Exception:
                url_with_v = url

            if request:
                return request.build_absolute_uri(url_with_v)
            return url_with_v
        except Exception:
            return None


class GameSerializer(serializers.ModelSerializer):
    icon_url = serializers.SerializerMethodField()
    category_id = serializers.SerializerMethodField()
    category_name = serializers.SerializerMethodField()
    category_image = serializers.SerializerMethodField()
    packages = serializers.SerializerMethodField()
    has_discount = serializers.BooleanField(read_only=True)

    input_type = serializers.SerializerMethodField()

    class Meta:
        model = Game
        fields = ['id', 'name', 'name_ar', 'name_en', 'icon_path', 'icon_url', 'created_at', 'category_id', 'category_name', 'category_image', 'packages', 'input_type', 'has_discount']

    def get_input_type(self, obj):
        return obj.input_type or 'id'

def _make_absolute_url(url, request=None):
    if not url:
        return ''
    if url.startswith('http://') or url.startswith('https://') or 'cloudinary.com' in url or 'res.cloudinary' in url:
        return url
    if request:
        return request.build_absolute_uri(url)
    base_domain = getattr(settings, 'BACKEND_URL', 'https://nishan-app-new.onrender.com').rstrip('/')
    return f"{base_domain}{url if url.startswith('/') else '/' + url}"

class GameSerializer(serializers.ModelSerializer):
    icon_url = serializers.SerializerMethodField()
    category_id = serializers.SerializerMethodField()
    category_name = serializers.SerializerMethodField()
    category_image = serializers.SerializerMethodField()
    packages = serializers.SerializerMethodField()
    has_discount = serializers.BooleanField(read_only=True)

    input_type = serializers.SerializerMethodField()

    class Meta:
        model = Game
        fields = ['id', 'name', 'name_ar', 'name_en', 'icon_path', 'icon_url', 'created_at', 'category_id', 'category_name', 'category_image', 'packages', 'input_type', 'has_discount']

    def get_input_type(self, obj):
        return obj.input_type or 'id'

    def get_icon_url(self, obj):
        request = self.context.get('request') if hasattr(self, 'context') else None
        icon = obj.icon_path
        if not icon:
            return ''
        try:
            url = icon.url
            try:
                local_path = icon.path
                mtime = int(os.path.getmtime(local_path))
                sep = '?' if '?' not in url else '&'
                url_with_v = f"{url}{sep}v={mtime}"
            except Exception:
                url_with_v = url
            return _make_absolute_url(url_with_v, request)
        except Exception:
            return ''

    def get_category_id(self, obj):
        try:
            return obj.category.id if obj.category else None
        except Exception:
            return None

    def get_category_name(self, obj):
        try:
            return obj.category.name if obj.category else ''
        except Exception:
            return ''

    def get_category_image(self, obj):
        request = self.context.get('request') if hasattr(self, 'context') else None
        cat = getattr(obj, 'category', None)
        if not cat or not getattr(cat, 'image', None):
            return ''
        try:
            url = cat.image.url
            try:
                local_path = cat.image.path
                mtime = int(os.path.getmtime(local_path))
                sep = '?' if '?' not in url else '&'
                url_with_v = f"{url}{sep}v={mtime}"
            except Exception:
                url_with_v = url
            return _make_absolute_url(url_with_v, request)
        except Exception:
            return ''

    def get_packages(self, obj):
        try:
            if hasattr(obj, 'active_packages'):
                pkgs = obj.active_packages
            else:
                pkgs = obj.packages.filter(is_active=True).order_by('sort_order', 'price')
            return PackageSerializer(pkgs, many=True, context=self.context).data
        except Exception:
            return []

class CategorySerializer(serializers.ModelSerializer):
    image_url = serializers.SerializerMethodField()
    has_discount = serializers.BooleanField(read_only=True)

    class Meta:
        model = Category
        fields = ['id', 'name', 'name_ar', 'name_en', 'image', 'image_url', 'is_active', 'sort_order', 'has_discount']

    def get_image_url(self, obj):
        request = self.context.get('request') if hasattr(self, 'context') else None
        img = getattr(obj, 'image', None)
        if not img or not getattr(img, 'name', None):
            return _make_absolute_url('/media/categories/cat_games.png', request)
        try:
            url = img.url
            try:
                local_path = img.path
                mtime = int(os.path.getmtime(local_path))
                sep = '?' if '?' not in url else '&'
                url_with_v = f"{url}{sep}v={mtime}"
            except Exception:
                url_with_v = url
            return _make_absolute_url(url_with_v, request)
        except Exception:
            return _make_absolute_url('/media/categories/cat_games.png', request)


class PackageSerializer(serializers.ModelSerializer):
    image_url = serializers.SerializerMethodField()
    discount_price = serializers.IntegerField(source='resolved_discount_price', read_only=True)
    discount_percent = serializers.IntegerField(source='resolved_discount_percent', read_only=True)
    is_on_sale = serializers.BooleanField(source='resolved_is_on_sale', read_only=True)
    promotion_end_date = serializers.SerializerMethodField()

    class Meta:
        model = Package
        fields = ['id', 'name', 'name_ar', 'name_en', 'price', 'image', 'image_url', 'note', 'note_ar', 'note_en', 'discount_percent', 'is_on_sale', 'discount_price', 'promotion_end_date']

    def get_promotion_end_date(self, obj):
        promo = obj.resolved_promotion
        if promo and promo.end_date:
            return promo.end_date.isoformat()
        return None

    def get_image_url(self, obj):
        request = self.context.get('request') if hasattr(self, 'context') else None
        img = getattr(obj, 'image', None)
        if not img or not getattr(img, 'name', None):
            # Fallback to parent game icon if present
            game = getattr(obj, 'game', None)
            if game and getattr(game, 'icon_path', None) and getattr(game.icon_path, 'name', None):
                return _make_absolute_url(game.icon_path.url, request)
            return _make_absolute_url('/media/categories/cat_cards.png', request)
        try:
            url = img.url
            try:
                local_path = img.path
                mtime = int(os.path.getmtime(local_path))
                sep = '?' if '?' not in url else '&'
                url_with_v = f"{url}{sep}v={mtime}"
            except Exception:
                url_with_v = url
            return _make_absolute_url(url_with_v, request)
        except Exception:
            return _make_absolute_url('/media/categories/cat_cards.png', request)


class TransactionSerializer(serializers.ModelSerializer):
    game_name = serializers.CharField(source='game.name', read_only=True)
    game_icon = serializers.SerializerMethodField()
    username = serializers.CharField(source='user.username', read_only=True)
    input_type = serializers.CharField(source='game.input_type', read_only=True)

    class Meta:
        model = Transaction
        fields = ['id', 'user', 'username', 'game', 'game_name', 'game_icon', 
                  'player_identifier', 'amount', 'package_name', 'status', 'provider_response', 'delivery_code', 'created_at', 'input_type']

    def get_game_icon(self, obj):
        request = self.context.get('request') if hasattr(self, 'context') else None
        icon = getattr(obj.game, 'icon_path', None)
        if not icon:
            return ''
        try:
            url = icon.url
            try:
                local_path = icon.path
                mtime = int(os.path.getmtime(local_path))
                sep = '?' if '?' not in url else '&'
                url_with_v = f"{url}{sep}v={mtime}"
            except Exception:
                url_with_v = url

            if request:
                return request.build_absolute_uri(url_with_v)
            return url_with_v
        except Exception:
            return ''


class AdViewSerializer(serializers.ModelSerializer):
    class Meta:
        model = AdView
        fields = ['id', 'user', 'viewed_at']


class SettingSerializer(serializers.ModelSerializer):
    class Meta:
        model = Setting
        fields = ['key', 'value']


class DailyRewardProgressSerializer(serializers.ModelSerializer):
    class Meta:
        model = DailyRewardProgress
        fields = ['date', 'tier_1_count', 'tier_2_points', 'tier_3_points', 'tier_4_points', 'tier_5_points']


class PointLedgerSerializer(serializers.ModelSerializer):
    class Meta:
        model = PointLedger
        fields = ['id', 'amount', 'source', 'description', 'created_at']


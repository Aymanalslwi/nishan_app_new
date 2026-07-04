import os

content = """{% extends 'dashboard/base.html' %}

{% block title %}إدارة البرامج والباقات - Nishan Admin{% endblock %}

{% block content %}
<div x-data="programsStore()" class="space-y-6 relative min-h-[calc(100vh-8rem)]">

    <!-- Page Header -->
    <div class="flex flex-col md:flex-row md:items-center justify-between gap-4 mb-6">
        <div>
            <h2 class="text-2xl font-bold text-white mb-1">البرامج والباقات</h2>
            <p class="text-slate-400 text-sm">إدارة البرامج المتاحة للشحن وباقاتها المختلفة</p>
        </div>
        <div class="flex items-center gap-2" x-show="activeTab === 'games'">
            <button @click="openGameModal(false)" class="btn-primary px-4 py-2 rounded-xl text-white font-semibold flex items-center gap-2 text-sm shadow-lg shadow-primary/30">
                <i data-lucide="plus" class="w-4 h-4"></i>
                إضافة برنامج جديد
            </button>
        </div>
        <div class="flex items-center gap-2" x-show="activeTab === 'packages'">
            <button @click="openPackageModal(false)" class="btn-primary px-4 py-2 rounded-xl text-white font-semibold flex items-center gap-2 text-sm shadow-lg shadow-emerald-500/30 bg-emerald-500 hover:bg-emerald-600">
                <i data-lucide="plus" class="w-4 h-4"></i>
                إضافة باقة جديدة
            </button>
        </div>
    </div>

    <!-- Stats Cards -->
    <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
        <div class="bg-dark/50 p-6 rounded-2xl border border-indigo-500/20 relative overflow-hidden group">
            <div class="absolute -right-6 -top-6 w-24 h-24 bg-indigo-500/20 rounded-full blur-2xl group-hover:bg-indigo-500/30 transition-all duration-500"></div>
            <div class="flex justify-between items-start mb-4 relative z-10">
                <div>
                    <p class="text-slate-400 text-sm font-medium mb-1">إجمالي البرامج</p>
                    <h3 class="text-3xl font-black text-white" x-text="games.length"></h3>
                </div>
                <div class="w-10 h-10 rounded-xl bg-indigo-500/20 flex items-center justify-center text-indigo-400">
                    <i data-lucide="layout-grid" class="w-5 h-5"></i>
                </div>
            </div>
        </div>

        <div class="bg-dark/50 p-6 rounded-2xl border border-purple-500/20 relative overflow-hidden group">
            <div class="absolute -right-6 -top-6 w-24 h-24 bg-purple-500/20 rounded-full blur-2xl group-hover:bg-purple-500/30 transition-all duration-500"></div>
            <div class="flex justify-between items-start mb-4 relative z-10">
                <div>
                    <p class="text-slate-400 text-sm font-medium mb-1">الفئات النشطة</p>
                    <h3 class="text-3xl font-black text-white" x-text="categories.length"></h3>
                </div>
                <div class="w-10 h-10 rounded-xl bg-purple-500/20 flex items-center justify-center text-purple-400">
                    <i data-lucide="layers" class="w-5 h-5"></i>
                </div>
            </div>
        </div>

        <div class="bg-dark/50 p-6 rounded-2xl border border-emerald-500/20 relative overflow-hidden group">
            <div class="absolute -right-6 -top-6 w-24 h-24 bg-emerald-500/20 rounded-full blur-2xl group-hover:bg-emerald-500/30 transition-all duration-500"></div>
            <div class="flex justify-between items-start mb-4 relative z-10">
                <div>
                    <p class="text-slate-400 text-sm font-medium mb-1">إجمالي الباقات</p>
                    <h3 class="text-3xl font-black text-white" x-text="packages.length"></h3>
                </div>
                <div class="w-10 h-10 rounded-xl bg-emerald-500/20 flex items-center justify-center text-emerald-400">
                    <i data-lucide="package" class="w-5 h-5"></i>
                </div>
            </div>
        </div>
    </div>

    <!-- Navigation Tabs -->
    <div class="flex items-center gap-2 mb-6 border-b border-white/10 pb-2">
        <button @click="activeTab = 'games'" 
                :class="activeTab === 'games' ? 'text-primary border-primary' : 'text-slate-400 border-transparent hover:text-slate-200'"
                class="px-4 py-2 border-b-2 font-semibold transition-all">
            البرامج
        </button>
        <button @click="activeTab = 'packages'" 
                :class="activeTab === 'packages' ? 'text-primary border-primary' : 'text-slate-400 border-transparent hover:text-slate-200'"
                class="px-4 py-2 border-b-2 font-semibold transition-all">
            الباقات
        </button>
        <button @click="activeTab = 'categories'" 
                :class="activeTab === 'categories' ? 'text-primary border-primary' : 'text-slate-400 border-transparent hover:text-slate-200'"
                class="px-4 py-2 border-b-2 font-semibold transition-all">
            الفئات
        </button>
    </div>

    <!-- Programs Table -->
    <div x-show="activeTab === 'games'" x-transition class="glass-panel rounded-2xl overflow-hidden border border-white/5 shadow-xl">
        <div class="overflow-x-auto">
            <table class="w-full text-sm text-right">
                <thead class="bg-black/40 text-slate-400 font-semibold uppercase text-xs">
                    <tr>
                        <th class="px-6 py-4">أيقونة</th>
                        <th class="px-6 py-4">المعرف (ID)</th>
                        <th class="px-6 py-4">اسم البرنامج</th>
                        <th class="px-6 py-4">الفئة</th>
                        <th class="px-6 py-4 text-center">الإجراءات</th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-white/5 text-slate-300">
                    <template x-for="game in games" :key="game.id">
                        <tr class="hover:bg-white/5 transition-colors group">
                            <td class="px-6 py-4">
                                <div class="w-10 h-10 rounded-xl bg-dark border border-white/10 overflow-hidden flex items-center justify-center">
                                    <template x-if="game.icon_path">
                                        <img :src="game.icon_path" class="w-full h-full object-cover">
                                    </template>
                                    <template x-if="!game.icon_path">
                                        <i data-lucide="layout-grid" class="w-5 h-5 text-slate-500"></i>
                                    </template>
                                </div>
                            </td>
                            <td class="px-6 py-4 font-mono text-xs text-slate-500 font-bold" x-text="game.id"></td>
                            <td class="px-6 py-4 font-bold text-white" x-text="game.name"></td>
                            <td class="px-6 py-4">
                                <span class="px-3 py-1 rounded-full bg-indigo-500/10 border border-indigo-500/20 text-indigo-400 text-xs font-bold" x-text="game.category"></span>
                            </td>
                            <td class="px-6 py-4 flex items-center justify-center gap-2">
                                <button @click="openGameModal(true, game)" class="p-2 bg-indigo-500/10 text-indigo-400 hover:bg-indigo-500/20 rounded-lg transition-colors" title="تعديل">
                                    <i data-lucide="edit" class="w-4 h-4"></i>
                                </button>
                                <button @click="deleteGame(game.id)" class="p-2 bg-pink-500/10 text-pink-400 hover:bg-pink-500/20 rounded-lg transition-colors" title="حذف">
                                    <i data-lucide="trash-2" class="w-4 h-4"></i>
                                </button>
                            </td>
                        </tr>
                    </template>
                    <tr x-show="games.length === 0">
                        <td colspan="5" class="px-6 py-12 text-center text-slate-500">
                            <i data-lucide="layout-grid" class="w-12 h-12 mx-auto mb-3 opacity-20"></i>
                            لا توجد برامج مضافة حالياً.
                        </td>
                    </tr>
                </tbody>
            </table>
        </div>
    </div>

    <!-- Packages Table -->
    <div x-show="activeTab === 'packages'" x-transition class="glass-panel rounded-2xl overflow-hidden border border-white/5 shadow-xl">
        <div class="overflow-x-auto">
            <table class="w-full text-sm text-right">
                <thead class="bg-black/40 text-slate-400 font-semibold uppercase text-xs">
                    <tr>
                        <th class="px-6 py-4">صورة</th>
                        <th class="px-6 py-4">اسم الباقة</th>
                        <th class="px-6 py-4">البرنامج</th>
                        <th class="px-6 py-4">السعر</th>
                        <th class="px-6 py-4">النص (ملاحظة)</th>
                        <th class="px-6 py-4 text-center">الإجراءات</th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-white/5 text-slate-300">
                    <template x-for="pkg in packages" :key="pkg.id">
                        <tr class="hover:bg-white/5 transition-colors group">
                            <td class="px-6 py-4">
                                <div class="w-12 h-12 rounded-lg bg-dark border border-white/10 overflow-hidden flex items-center justify-center">
                                    <template x-if="pkg.image">
                                        <img :src="pkg.image" class="w-full h-full object-cover">
                                    </template>
                                    <template x-if="!pkg.image">
                                        <i data-lucide="package" class="w-5 h-5 text-slate-500"></i>
                                    </template>
                                </div>
                            </td>
                            <td class="px-6 py-4 font-bold text-emerald-400" x-text="pkg.name"></td>
                            <td class="px-6 py-4 font-bold text-slate-200" x-text="pkg.game_name"></td>
                            <td class="px-6 py-4 font-black text-white" x-text="pkg.price + ' نقطة'"></td>
                            <td class="px-6 py-4 text-slate-500 text-xs" x-text="pkg.note"></td>
                            <td class="px-6 py-4 flex items-center justify-center gap-2">
                                <button @click="openPackageModal(true, pkg)" class="p-2 bg-indigo-500/10 text-indigo-400 hover:bg-indigo-500/20 rounded-lg transition-colors" title="تعديل">
                                    <i data-lucide="edit" class="w-4 h-4"></i>
                                </button>
                                <button @click="deletePackage(pkg.id)" class="p-2 bg-pink-500/10 text-pink-400 hover:bg-pink-500/20 rounded-lg transition-colors" title="حذف">
                                    <i data-lucide="trash-2" class="w-4 h-4"></i>
                                </button>
                            </td>
                        </tr>
                    </template>
                    <tr x-show="packages.length === 0">
                        <td colspan="6" class="px-6 py-12 text-center text-slate-500">
                            <i data-lucide="package" class="w-12 h-12 mx-auto mb-3 opacity-20"></i>
                            لا توجد باقات مضافة حالياً.
                        </td>
                    </tr>
                </tbody>
            </table>
        </div>
    </div>
    
    <!-- Categories Table Placeholder -->
    <div x-show="activeTab === 'categories'" x-transition class="glass-panel rounded-2xl overflow-hidden border border-white/5 shadow-xl p-6 flex flex-col items-center justify-center min-h-[300px]">
        <i data-lucide="layers" class="w-16 h-16 text-slate-600 mb-4"></i>
        <h3 class="text-xl font-bold text-white mb-2">إدارة الفئات قيد التطوير</h3>
        <p class="text-slate-400 text-sm">سيتم إضافة التحكم الكامل في الفئات قريباً.</p>
    </div>

    <!-- Modal: Add/Edit Game -->
    <div x-show="isGameModalOpen" 
         x-transition.opacity
         class="fixed inset-0 z-[100] flex items-center justify-center bg-black/60 backdrop-blur-sm"
         style="display: none;">
        <div @click.away="isGameModalOpen = false" 
             x-transition.scale.origin.bottom
             class="glass-panel w-full max-w-md rounded-2xl border border-white/10 shadow-2xl overflow-hidden flex flex-col max-h-[90vh]">
            
            <div class="p-5 border-b border-white/10 flex justify-between items-center bg-dark/50">
                <h3 class="text-xl font-black text-white" x-text="isEditGame ? 'تعديل البرنامج' : 'إضافة برنامج جديد'"></h3>
                <button @click="isGameModalOpen = false" class="text-slate-400 hover:text-white transition-colors">
                    <i data-lucide="x" class="w-5 h-5"></i>
                </button>
            </div>
            
            <div class="p-6 overflow-y-auto custom-scrollbar">
                <form id="gameForm" @submit.prevent="submitGame" class="space-y-4">
                    {% csrf_token %}
                    <div>
                        <label class="block text-sm font-semibold text-slate-300 mb-1">معرف البرنامج (بالإنجليزي، مثلا pubg)</label>
                        <input type="text" x-model="gameForm.id" :readonly="isEditGame" :class="isEditGame ? 'opacity-50 cursor-not-allowed' : ''" class="w-full bg-dark border border-white/10 rounded-xl px-4 py-3 text-white focus:outline-none focus:border-primary transition-colors text-left" dir="ltr" required>
                    </div>
                    <div>
                        <label class="block text-sm font-semibold text-slate-300 mb-1">اسم البرنامج</label>
                        <input type="text" x-model="gameForm.name" class="w-full bg-dark border border-white/10 rounded-xl px-4 py-3 text-white focus:outline-none focus:border-primary transition-colors" required>
                    </div>
                    <div>
                        <label class="block text-sm font-semibold text-slate-300 mb-1">الفئة</label>
                        <select x-model="gameForm.category_id" class="w-full bg-dark border border-white/10 rounded-xl px-4 py-3 text-white focus:outline-none focus:border-primary transition-colors cursor-pointer">
                            <option value="">-- اختر الفئة --</option>
                            <template x-for="c in categories" :key="c.id">
                                <option :value="c.id" x-text="c.name" class="text-black"></option>
                            </template>
                        </select>
                    </div>
                    <div>
                        <label class="block text-sm font-semibold text-slate-300 mb-1">صورة البرنامج (اختياري)</label>
                        <input type="file" id="gameIcon" accept="image/*" class="w-full text-sm text-slate-400 file:mr-4 file:py-2 file:px-4 file:rounded-xl file:border-0 file:text-sm file:font-bold file:bg-indigo-500/10 file:text-indigo-400 hover:file:bg-indigo-500/20 cursor-pointer">
                    </div>
                    <div class="pt-4 border-t border-white/10 flex gap-3">
                        <button type="submit" class="flex-1 btn-primary py-3 rounded-xl font-bold flex items-center justify-center gap-2" :disabled="isLoading">
                            <span x-show="!isLoading" x-text="isEditGame ? 'حفظ التعديلات' : 'إضافة البرنامج'"></span>
                            <i x-show="isLoading" data-lucide="loader-2" class="w-5 h-5 animate-spin"></i>
                        </button>
                        <button type="button" @click="isGameModalOpen = false" class="px-6 py-3 bg-dark hover:bg-white/5 border border-white/10 rounded-xl font-bold text-slate-300 transition-colors">
                            إلغاء
                        </button>
                    </div>
                </form>
            </div>
        </div>
    </div>

    <!-- Modal: Add/Edit Package -->
    <div x-show="isPackageModalOpen" 
         x-transition.opacity
         class="fixed inset-0 z-[100] flex items-center justify-center bg-black/60 backdrop-blur-sm"
         style="display: none;">
        <div @click.away="isPackageModalOpen = false" 
             x-transition.scale.origin.bottom
             class="glass-panel w-full max-w-md rounded-2xl border border-white/10 shadow-2xl overflow-hidden flex flex-col max-h-[90vh]">
            
            <div class="p-5 border-b border-emerald-500/20 flex justify-between items-center bg-emerald-500/5">
                <h3 class="text-xl font-black text-emerald-400" x-text="isEditPackage ? 'تعديل الباقة' : 'إضافة باقة جديدة'"></h3>
                <button @click="isPackageModalOpen = false" class="text-slate-400 hover:text-white transition-colors">
                    <i data-lucide="x" class="w-5 h-5"></i>
                </button>
            </div>
            
            <div class="p-6 overflow-y-auto custom-scrollbar">
                <form id="packageForm" @submit.prevent="submitPackage" class="space-y-4">
                    {% csrf_token %}
                    <div>
                        <label class="block text-sm font-semibold text-slate-300 mb-1">البرنامج التابع لها</label>
                        <select x-model="packageForm.game_id" class="w-full bg-dark border border-white/10 rounded-xl px-4 py-3 text-white focus:outline-none focus:border-emerald-500 transition-colors cursor-pointer" required>
                            <option value="">-- اختر البرنامج --</option>
                            <template x-for="g in games" :key="g.id">
                                <option :value="g.id" x-text="g.name" class="text-black"></option>
                            </template>
                        </select>
                    </div>
                    <div>
                        <label class="block text-sm font-semibold text-slate-300 mb-1">اسم الباقة (مثال: 60 جوهرة)</label>
                        <input type="text" x-model="packageForm.name" class="w-full bg-dark border border-white/10 rounded-xl px-4 py-3 text-white focus:outline-none focus:border-emerald-500 transition-colors" required>
                    </div>
                    <div>
                        <label class="block text-sm font-semibold text-slate-300 mb-1">السعر (بالنقاط)</label>
                        <input type="number" x-model="packageForm.price" class="w-full bg-dark border border-white/10 rounded-xl px-4 py-3 text-white focus:outline-none focus:border-emerald-500 transition-colors" required>
                    </div>
                    <div>
                        <label class="block text-sm font-semibold text-slate-300 mb-1">نص إضافي / ملاحظة (اختياري)</label>
                        <input type="text" x-model="packageForm.note" class="w-full bg-dark border border-white/10 rounded-xl px-4 py-3 text-white focus:outline-none focus:border-emerald-500 transition-colors">
                    </div>
                    <div>
                        <label class="block text-sm font-semibold text-slate-300 mb-1">صورة الباقة (اختياري)</label>
                        <input type="file" id="packageImage" accept="image/*" class="w-full text-sm text-slate-400 file:mr-4 file:py-2 file:px-4 file:rounded-xl file:border-0 file:text-sm file:font-bold file:bg-emerald-500/10 file:text-emerald-400 hover:file:bg-emerald-500/20 cursor-pointer">
                    </div>
                    
                    <div class="pt-4 border-t border-white/10 flex gap-3">
                        <button type="submit" class="flex-1 bg-emerald-500 hover:bg-emerald-600 text-white py-3 rounded-xl font-bold flex items-center justify-center gap-2 transition-colors" :disabled="isLoading">
                            <span x-show="!isLoading" x-text="isEditPackage ? 'حفظ التعديلات' : 'إضافة الباقة'"></span>
                            <i x-show="isLoading" data-lucide="loader-2" class="w-5 h-5 animate-spin"></i>
                        </button>
                        <button type="button" @click="isPackageModalOpen = false" class="px-6 py-3 bg-dark hover:bg-white/5 border border-white/10 rounded-xl font-bold text-slate-300 transition-colors">
                            إلغاء
                        </button>
                    </div>
                </form>
            </div>
        </div>
    </div>

</div>
{% endblock %}

{% block extra_scripts %}
<script id="games-data" type="application/json">{{ games_json|safe }}</script>
<script id="categories-data" type="application/json">{{ categories_json|safe }}</script>
<script id="packages-data" type="application/json">{{ packages_json|safe }}</script>
<script>
    function programsStore() {
        return {
            games: JSON.parse(document.getElementById('games-data').textContent || '[]'),
            categories: JSON.parse(document.getElementById('categories-data').textContent || '[]'),
            packages: JSON.parse(document.getElementById('packages-data').textContent || '[]'),
            activeTab: '{{ active_tab|default:"games" }}',
            
            // UI State
            isLoading: false,
            
            // Game Modal
            isGameModalOpen: false,
            isEditGame: false,
            gameForm: { id: '', name: '', category_id: '' },
            
            // Package Modal
            isPackageModalOpen: false,
            isEditPackage: false,
            packageForm: { id: null, game_id: '', name: '', price: '', note: '' },
            
            init() {
                this.$watch('activeTab', () => setTimeout(() => lucide.createIcons(), 50));
            },
            
            // ---- Games API ----
            openGameModal(isEdit, game = null) {
                this.isEditGame = isEdit;
                document.getElementById('gameIcon').value = '';
                if (isEdit && game) {
                    // Match category_id from category name
                    let catId = '';
                    const cat = this.categories.find(c => c.name === game.category);
                    if(cat) catId = cat.id;
                    
                    this.gameForm = { 
                        id: game.id, 
                        name: game.name, 
                        category_id: catId 
                    };
                } else {
                    this.gameForm = { id: '', name: '', category_id: '' };
                }
                this.isGameModalOpen = true;
            },
            
            async submitGame() {
                this.isLoading = true;
                const fd = new FormData();
                fd.append('csrfmiddlewaretoken', document.querySelector('[name=csrfmiddlewaretoken]').value);
                fd.append('id', this.gameForm.id);
                fd.append('name', this.gameForm.name);
                if (this.gameForm.category_id) fd.append('category_id', this.gameForm.category_id);
                
                const fileInput = document.getElementById('gameIcon');
                if (fileInput.files.length > 0) {
                    fd.append('icon', fileInput.files[0]);
                }
                
                const url = this.isEditGame ? `/dashboard/games/edit/${this.gameForm.id}/` : `/dashboard/games/add/`;
                
                try {
                    const res = await fetch(url, { method: 'POST', body: fd });
                    const data = await res.json();
                    if (data.status === 'success') {
                        window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: data.message, tags: 'success' } }));
                        this.isGameModalOpen = false;
                        setTimeout(() => window.location.reload(), 1000);
                    } else {
                        window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: data.message, tags: 'error' } }));
                    }
                } catch(e) {
                    window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: 'حدث خطأ في الاتصال', tags: 'error' } }));
                }
                this.isLoading = false;
            },
            
            async deleteGame(gameId) {
                if(!confirm('هل أنت متأكد من حذف هذا البرنامج؟ سيتم حذف جميع الباقات المرتبطة به!')) return;
                
                const fd = new FormData();
                fd.append('csrfmiddlewaretoken', document.querySelector('[name=csrfmiddlewaretoken]').value);
                
                try {
                    const res = await fetch(`/dashboard/games/delete/${gameId}/`, { method: 'POST', body: fd });
                    const data = await res.json();
                    if (data.status === 'success') {
                        window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: data.message, tags: 'success' } }));
                        this.games = this.games.filter(g => g.id !== gameId);
                        this.packages = this.packages.filter(p => p.game_id !== gameId);
                    } else {
                        window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: data.message, tags: 'error' } }));
                    }
                } catch(e) {}
            },
            
            // ---- Packages API ----
            openPackageModal(isEdit, pkg = null) {
                this.isEditPackage = isEdit;
                document.getElementById('packageImage').value = '';
                if (isEdit && pkg) {
                    let gameId = '';
                    const game = this.games.find(g => g.name === pkg.game_name);
                    if(game) gameId = game.id;
                    
                    this.packageForm = { 
                        id: pkg.id, 
                        game_id: gameId, 
                        name: pkg.name, 
                        price: pkg.price,
                        note: pkg.note || ''
                    };
                } else {
                    this.packageForm = { id: null, game_id: '', name: '', price: '', note: '' };
                }
                this.isPackageModalOpen = true;
            },
            
            async submitPackage() {
                this.isLoading = true;
                const fd = new FormData();
                fd.append('csrfmiddlewaretoken', document.querySelector('[name=csrfmiddlewaretoken]').value);
                fd.append('game_id', this.packageForm.game_id);
                fd.append('name', this.packageForm.name);
                fd.append('price', this.packageForm.price);
                fd.append('note', this.packageForm.note);
                
                const fileInput = document.getElementById('packageImage');
                if (fileInput.files.length > 0) {
                    fd.append('image', fileInput.files[0]);
                }
                
                const url = this.isEditPackage ? `/dashboard/packages/edit/${this.packageForm.id}/` : `/dashboard/packages/add/`;
                
                try {
                    const res = await fetch(url, { method: 'POST', body: fd });
                    const data = await res.json();
                    if (data.status === 'success') {
                        window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: data.message, tags: 'success' } }));
                        this.isPackageModalOpen = false;
                        setTimeout(() => window.location.reload(), 1000);
                    } else {
                        window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: data.message, tags: 'error' } }));
                    }
                } catch(e) {
                    window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: 'حدث خطأ في الاتصال', tags: 'error' } }));
                }
                this.isLoading = false;
            },
            
            async deletePackage(pkgId) {
                if(!confirm('هل أنت متأكد من حذف هذه الباقة؟')) return;
                
                const fd = new FormData();
                fd.append('csrfmiddlewaretoken', document.querySelector('[name=csrfmiddlewaretoken]').value);
                
                try {
                    const res = await fetch(`/dashboard/packages/delete/${pkgId}/`, { method: 'POST', body: fd });
                    const data = await res.json();
                    if (data.status === 'success') {
                        window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: data.message, tags: 'success' } }));
                        this.packages = this.packages.filter(p => p.id !== pkgId);
                    } else {
                        window.dispatchEvent(new CustomEvent('show-toast', { detail: { text: data.message, tags: 'error' } }));
                    }
                } catch(e) {}
            }
        }
    }
</script>
{% endblock %}
"""

path = 'c:/Users/user/Desktop/aps/nishan_app_new/backend/dashboard/templates/dashboard/games_apps.html'
with open(path, 'w', encoding='utf-8') as f:
    f.write(content)

print("Replaced games_apps.html successfully")

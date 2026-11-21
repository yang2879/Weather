// entry/src/main/ets/database/DatabaseHelper.ets
import relationalStore from '@ohos.data.relationalStore';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const LOG_DOMAIN: number = 0x0001;
const LOG_TAG: string = 'WeatherDB';

export interface UserInfo {
  account: string;
  password: string;
  nickname: string;
  avatar?: string;
}

export interface Subscription {
  id: number;
  cityName: string;
  alertType: string;
  createTime: string;
}

export interface CommentData {
  id: number;
  userAccount: string;
  userNickname: string;
  content: string;
  createTime: string;
}

export default class DatabaseHelper {
  private static instance: DatabaseHelper;
  private rdbStore: relationalStore.RdbStore | null = null;
  private context: common.UIAbilityContext;
  private isInitialized: boolean = false;
  private initCallbacks: Array<() => void> = [];

  private constructor(context: common.UIAbilityContext) {
    this.context = context;
    hilog.info(LOG_DOMAIN, LOG_TAG, 'DatabaseHelper 构造函数执行');
    this.initDatabase();
  }

  public static getInstance(context: common.UIAbilityContext): DatabaseHelper {
    if (!DatabaseHelper.instance) {
      DatabaseHelper.instance = new DatabaseHelper(context);
    }
    return DatabaseHelper.instance;
  }

  // ✅ 新增：检查数据库是否已初始化
  public isReady(): boolean {
    return this.isInitialized && this.rdbStore !== null;
  }

  // ✅ 新增：等待数据库初始化完成
  public waitForReady(): Promise<void> {
    return new Promise((resolve) => {
      if (this.isReady()) {
        resolve();
        return;
      }
      this.initCallbacks.push(resolve);
    });
  }

  private initDatabase(): void {
    const STORE_CONFIG: relationalStore.StoreConfig = {
      name: 'WeatherApp.db',
      securityLevel: relationalStore.SecurityLevel.S1,
    };
    relationalStore.getRdbStore(this.context, STORE_CONFIG, (err: BusinessError, store: relationalStore.RdbStore) => {
      if (err) {
        hilog.error(LOG_DOMAIN, LOG_TAG, '获取RdbStore失败: %{public}s', err.message);
        return;
      }
      this.rdbStore = store;
      this.isInitialized = true;
      hilog.info(LOG_DOMAIN, LOG_TAG, 'RdbStore获取成功');
      this.createTables();

      // ✅ 触发所有等待的回调
      this.initCallbacks.forEach(cb => cb());
      this.initCallbacks = [];
    });
  }

  private createTables(): void {
    if (!this.rdbStore) {
      hilog.error(LOG_DOMAIN, LOG_TAG, 'createTables: rdbStore为空');
      return;
    }

    const sqls: string[] = [
      `CREATE TABLE IF NOT EXISTS USER (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account TEXT NOT NULL UNIQUE,
        password TEXT NOT NULL,
        nickname TEXT,
        avatar TEXT
      )`,
      `CREATE TABLE IF NOT EXISTS COLLECTION (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_account TEXT NOT NULL,
        city_name TEXT NOT NULL,
        UNIQUE(user_account, city_name) ON CONFLICT IGNORE
      )`,
      `CREATE TABLE IF NOT EXISTS SUBSCRIPTION (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_account TEXT NOT NULL,
        city_name TEXT NOT NULL,
        alert_type TEXT NOT NULL,
        is_active INTEGER DEFAULT 1,
        create_time DATETIME DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(user_account, city_name, alert_type) ON CONFLICT IGNORE
      )`,
      `CREATE TABLE IF NOT EXISTS COMMENT (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        city_name TEXT NOT NULL,
        user_account TEXT NOT NULL,
        user_nickname TEXT NOT NULL,
        content TEXT NOT NULL,
        create_time DATETIME DEFAULT CURRENT_TIMESTAMP
      )`
    ];

    sqls.forEach((sql) => {
      this.rdbStore!.executeSql(sql, (err: BusinessError) => {
        if (err) {
          hilog.error(LOG_DOMAIN, LOG_TAG, '建表失败: %{public}s', err.message);
        }
      });
    });
    hilog.info(LOG_DOMAIN, LOG_TAG, '所有表创建/检查完成');
  }

  // ==================== 用户相关 ====================
  public registerUser(user: UserInfo): Promise<boolean> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const bucket: relationalStore.ValuesBucket = {
        account: user.account,
        password: user.password,
        nickname: user.nickname,
        avatar: user.avatar || ''
      };
      this.rdbStore.insert('USER', bucket, (err: BusinessError, rowId: number) => {
        if (err) {
          hilog.error(LOG_DOMAIN, LOG_TAG, '注册失败: %{public}s', err.message);
          reject(err);
        } else {
          hilog.info(LOG_DOMAIN, LOG_TAG, '注册成功 rowId: %{public}d', rowId);
          resolve(true);
        }
      });
    });
  }

  public login(account: string, password: string): Promise<UserInfo | null> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('USER');
      predicates.equalTo('account', account).and().equalTo('password', password);
      this.rdbStore.query(predicates, ['account', 'password', 'nickname', 'avatar'], (err: BusinessError, resultSet: relationalStore.ResultSet) => {
        if (err) {
          reject(err);
          return;
        }
        let user: UserInfo | null = null;
        if (resultSet.goToFirstRow()) {
          const accountIndex = resultSet.getColumnIndex('account');
          const pwdIndex = resultSet.getColumnIndex('password');
          const nickIndex = resultSet.getColumnIndex('nickname');
          const avatarIndex = resultSet.getColumnIndex('avatar');
          user = {
            account: resultSet.getString(accountIndex),
            password: resultSet.getString(pwdIndex),
            nickname: resultSet.getString(nickIndex),
            avatar: resultSet.getString(avatarIndex)
          };
        }
        resultSet.close();
        resolve(user);
      });
    });
  }

  public getUserByAccount(account: string): Promise<UserInfo | null> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('USER');
      predicates.equalTo('account', account);
      this.rdbStore.query(predicates, ['account', 'password', 'nickname', 'avatar'], (err: BusinessError, resultSet: relationalStore.ResultSet) => {
        if (err) {
          reject(err);
          return;
        }
        let user: UserInfo | null = null;
        if (resultSet.goToFirstRow()) {
          const accountIndex = resultSet.getColumnIndex('account');
          const pwdIndex = resultSet.getColumnIndex('password');
          const nickIndex = resultSet.getColumnIndex('nickname');
          const avatarIndex = resultSet.getColumnIndex('avatar');
          user = {
            account: resultSet.getString(accountIndex),
            password: resultSet.getString(pwdIndex),
            nickname: resultSet.getString(nickIndex),
            avatar: resultSet.getString(avatarIndex)
          };
        }
        resultSet.close();
        resolve(user);
      });
    });
  }

  // ==================== 收藏相关 ====================
  public addFavorite(account: string, cityName: string): Promise<boolean> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const bucket: relationalStore.ValuesBucket = {
        user_account: account,
        city_name: cityName
      };
      this.rdbStore.insert('COLLECTION', bucket, (err: BusinessError) => {
        if (err) {
          if (err.code === 14800009) {
            resolve(true);
          } else {
            reject(err);
          }
        } else {
          resolve(true);
        }
      });
    });
  }

  public removeFavorite(account: string, cityName: string): Promise<boolean> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('COLLECTION');
      predicates.equalTo('user_account', account).and().equalTo('city_name', cityName);
      this.rdbStore.delete(predicates, (err: BusinessError) => {
        if (err) reject(err);
        else resolve(true);
      });
    });
  }

  public getFavorites(account: string): Promise<string[]> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('COLLECTION');
      predicates.equalTo('user_account', account);
      this.rdbStore.query(predicates, ['city_name'], (err: BusinessError, resultSet: relationalStore.ResultSet) => {
        if (err) {
          reject(err);
          return;
        }
        const cities: string[] = [];
        while (resultSet.goToNextRow()) {
          const index = resultSet.getColumnIndex('city_name');
          cities.push(resultSet.getString(index));
        }
        resultSet.close();
        resolve(cities);
      });
    });
  }

  public isFavorite(account: string, cityName: string): Promise<boolean> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('COLLECTION');
      predicates.equalTo('user_account', account).and().equalTo('city_name', cityName);
      this.rdbStore.query(predicates, ['id'], (err: BusinessError, resultSet: relationalStore.ResultSet) => {
        if (err) {
          reject(err);
          return;
        }
        const exists = resultSet.goToFirstRow();
        resultSet.close();
        resolve(exists);
      });
    });
  }

  // ==================== 订阅相关 ====================
  public addSubscription(account: string, cityName: string, alertType: string): Promise<boolean> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const bucket: relationalStore.ValuesBucket = {
        user_account: account,
        city_name: cityName,
        alert_type: alertType,
        is_active: 1
      };
      this.rdbStore.insert('SUBSCRIPTION', bucket, (err: BusinessError) => {
        if (err) {
          if (err.code === 14800009) {
            resolve(true);
          } else {
            reject(err);
          }
        } else {
          resolve(true);
        }
      });
    });
  }

  public getSubscriptionsByCity(account: string, cityName: string): Promise<string[]> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('SUBSCRIPTION');
      predicates.equalTo('user_account', account)
        .and().equalTo('city_name', cityName)
        .and().equalTo('is_active', 1);
      this.rdbStore.query(predicates, ['alert_type'], (err: BusinessError, resultSet: relationalStore.ResultSet) => {
        if (err) {
          reject(err);
          return;
        }
        const types: string[] = [];
        while (resultSet.goToNextRow()) {
          const idx = resultSet.getColumnIndex('alert_type');
          types.push(resultSet.getString(idx));
        }
        resultSet.close();
        resolve(types);
      });
    });
  }

  public cancelSubscriptionByCity(account: string, cityName: string): Promise<boolean> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('SUBSCRIPTION');
      predicates.equalTo('user_account', account).and().equalTo('city_name', cityName);
      const bucket: relationalStore.ValuesBucket = { is_active: 0 };
      this.rdbStore.update(bucket, predicates, (err: BusinessError) => {
        if (err) reject(err);
        else resolve(true);
      });
    });
  }

  public getSubscriptions(account: string): Promise<Subscription[]> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('SUBSCRIPTION');
      predicates.equalTo('user_account', account).and().equalTo('is_active', 1);
      this.rdbStore.query(predicates, ['id', 'city_name', 'alert_type', 'create_time'], (err, resultSet) => {
        if (err) {
          reject(err);
          return;
        }
        const list: Subscription[] = [];
        while (resultSet.goToNextRow()) {
          const id = resultSet.getLong(resultSet.getColumnIndex('id'));
          const cityName = resultSet.getString(resultSet.getColumnIndex('city_name'));
          const alertType = resultSet.getString(resultSet.getColumnIndex('alert_type'));
          const createTime = resultSet.getString(resultSet.getColumnIndex('create_time'));
          list.push({ id, cityName, alertType, createTime });
        }
        resultSet.close();
        hilog.info(LOG_DOMAIN, LOG_TAG, 'getSubscriptions 查询成功: %{public}d条', list.length);
        resolve(list);
      });
    });
  }

  public removeSubscription(account: string, cityName: string, alertType: string): Promise<boolean> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('SUBSCRIPTION');
      predicates.equalTo('user_account', account)
        .and().equalTo('city_name', cityName)
        .and().equalTo('alert_type', alertType);
      this.rdbStore.delete(predicates, (err: BusinessError) => {
        if (err) reject(err);
        else resolve(true);
      });
    });
  }

  // ==================== 评论相关 ====================
  public getComments(cityName: string): Promise<CommentData[]> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('COMMENT');
      predicates.equalTo('city_name', cityName);
      predicates.orderByDesc('create_time');
      this.rdbStore.query(predicates, ['id', 'user_account', 'user_nickname', 'content', 'create_time'], (err: BusinessError, resultSet: relationalStore.ResultSet) => {
        if (err) {
          reject(err);
          return;
        }
        const list: CommentData[] = [];
        while (resultSet.goToNextRow()) {
          const id = resultSet.getLong(resultSet.getColumnIndex('id'));
          const userAccount = resultSet.getString(resultSet.getColumnIndex('user_account'));
          const userNickname = resultSet.getString(resultSet.getColumnIndex('user_nickname'));
          const content = resultSet.getString(resultSet.getColumnIndex('content'));
          const createTime = resultSet.getString(resultSet.getColumnIndex('create_time'));
          list.push({ id, userAccount, userNickname, content, createTime });
        }
        resultSet.close();
        resolve(list);
      });
    });
  }

  public addComment(cityName: string, userAccount: string, userNickname: string, content: string): Promise<boolean> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      if (!content.trim()) {
        reject('内容不能为空');
        return;
      }
      const bucket: relationalStore.ValuesBucket = {
        city_name: cityName,
        user_account: userAccount,
        user_nickname: userNickname,
        content: content.trim()
      };
      this.rdbStore.insert('COMMENT', bucket, (err: BusinessError) => {
        if (err) reject(err);
        else resolve(true);
      });
    });
  }

  public deleteComment(commentId: number, userAccount: string): Promise<boolean> {
    return new Promise((resolve, reject) => {
      if (!this.rdbStore) {
        reject('数据库未初始化');
        return;
      }
      const predicates = new relationalStore.RdbPredicates('COMMENT');
      predicates.equalTo('id', commentId).and().equalTo('user_account', userAccount);
      this.rdbStore.delete(predicates, (err: BusinessError) => {
        if (err) reject(err);
        else resolve(true);
      });
    });
  }
}